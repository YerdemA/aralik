// One duel room: a Durable Object named after its code.
//
// Uses the WebSocket Hibernation API, so an idle room (players thinking)
// costs nothing: the state lives in storage, each socket remembers its seat,
// and the alarm drives the clock. The rules are in duel.js.
//
// The alarm does three jobs: the rules' own times (stored as 'due'), while
// someone may be gone, a check for connections that went silent
// (liveness.js), and a bot's next step (bot.js, state.bot.queue);
// whichever comes first.
//
// A bot (from the random lobby) sits in seat 0 without a socket: messages
// to it go nowhere, and bot.plan turns what the room sent into its next
// steps (lock, next, react, rematch), which the alarm carries out.

import { allowReaction } from './reactions.js';
import { DurableObject } from 'cloudflare:workers';
import * as bots from './bot.js';
import { loadContent, scaleOn } from './content.js';
import { turkeyDayIndex } from './days.js';
import * as duel from './duel.js';
import { mathScale, pickMathQuestions } from './math.js';
import * as ranked from './ranked.js';
import {
  CHECK_MS,
  IDLE_CHECK_MS,
  isStale,
  nextAlarm,
  PING,
  PONG,
  pings,
} from './liveness.js';

const DEFAULT_CONTENT_BASE = 'https://yerdema.github.io/aralik/content/';
const MAX_MESSAGE_BYTES = 512;

export class DuelRoom extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.env = env;
    // Answered by the runtime itself, without waking the room.
    this.ctx.setWebSocketAutoResponse(
      new WebSocketRequestResponsePair(PING, PONG),
    );
  }

  content(now) {
    return loadContent(
      this.env.CONTENT_BASE ?? DEFAULT_CONTENT_BASE,
      fetch,
      now,
    );
  }

  async fetch(request) {
    const url = new URL(request.url);
    const now = Date.now();
    if (url.pathname === '/create') {
      return this.ctx.blockConcurrencyWhile(async () => {
        const state = await this.ctx.storage.get('state');
        if (!duel.isFree(state, now)) return new Response(null, { status: 409 });
        const code = url.searchParams.get('code');
        let bot = null;
        try {
          const text = await request.text();
          bot = text ? JSON.parse(text) : null;
        } catch {
          return new Response(null, { status: 400 });
        }
        await this.ctx.storage.deleteAll();
        const created = duel.createRoom(
          code,
          now,
          url.searchParams.get('mode') ?? 'bank',
          url.searchParams.get('ranked') === '1',
        );
        if (!bot?.id || !bot.persona) {
          await this.apply(created);
          return new Response(null, { status: 201 });
        }
        const seated = duel.join(
          created.state,
          bots.botPlayer(bot, duel.secret()),
          now,
          () => null, // one player: no questions yet
        );
        await this.apply({
          state: {
            ...seated.state,
            bot: { seat: seated.seat, id: bot.id, persona: bot.persona, queue: [] },
          },
          out: [],
          alarm: created.alarm,
        });
        return new Response(null, { status: 201 });
      });
    }
    if (request.headers.get('upgrade') !== 'websocket') {
      return new Response(null, { status: 426 });
    }
    const [client, server] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(server);
    await this.ctx.blockConcurrencyWhile(() =>
      this.seat(server, url.searchParams, now),
    );
    return new Response(null, { status: 101, webSocket: client });
  }

  async seat(socket, params, now) {
    const refuse = (code) => {
      socket.send(JSON.stringify({ t: 'error', code }));
      socket.close(4000, code);
    };
    const player = duel.playerFrom(params);
    if (player.error) return refuse(player.error);
    const { name, bank, look, rematch, math, mathVersion } = player;
    const seat = (n) =>
      socket.serializeAttachment({ seat: n, hb: pings(params), at: now });

    const state = await this.ctx.storage.get('state');
    const token = params.get('rejoin');
    if (token && params.get('resign') === '1') {
      // Left the app mid-duel and gave up from the home screen.
      const gone = duel.resignWith(state, token, now);
      if (gone.error) return refuse(gone.error);
      this.drop(gone.seat);
      seat(gone.seat);
      return this.apply(gone);
    }
    if (token) {
      // Back after a dropped connection.
      const back = duel.rejoin(state, token, now);
      if (back.error) return refuse(back.error);
      this.drop(back.seat);
      seat(back.seat);
      return this.apply(back);
    }
    let content;
    try {
      content = await this.content(now);
    } catch {
      return refuse('server_error');
    }
    const today = turkeyDayIndex(now);
    // In a random opponent's room, the leaderboard account (if the app
    // sent one and it checks out) for the monthly table.
    const pid = state?.ranked
      ? await ranked.accountOf(this.env.DB, params)
      : null;
    const result = duel.join(
      state,
      { name, bank, look, pid, token: duel.secret(), rematch, math, mathVersion },
      now,
      state?.mode === 'math'
        ? (_limit, _exclude, version) =>
          pickMathQuestions(duel.randomInt, undefined, version)
        : (limit) => duel.pickDuelQuestions(content, limit, today, duel.randomInt),
    );
    if (result.error) return refuse(result.error);
    seat(result.seat);
    await this.apply(result);
  }

  async webSocketMessage(socket, raw) {
    if (typeof raw !== 'string' || raw.length > MAX_MESSAGE_BYTES) return;
    let msg;
    try {
      msg = JSON.parse(raw);
    } catch {
      return;
    }
    const seat = socket.deserializeAttachment()?.seat;
    if (seat !== 0 && seat !== 1) return;
    const now = Date.now();
    const state = await this.ctx.storage.get('state');
    if (!state) return;
    if (msg?.t === 'lock') {
      const content = await this.content(now);
      await this.apply(duel.lock(state, seat, msg, now, content));
    } else if (msg?.t === 'next') {
      await this.apply(duel.next(state, seat, msg, now));
    } else if (msg?.t === 'resign') {
      await this.apply(duel.resign(state, seat, now));
    } else if (msg?.t === 'rematch') {
      let content;
      try {
        content = await this.content(now);
      } catch {
        return;
      }
      await this.apply(
        duel.rematch(state, seat, now, this.rematchPick(state, content, now), duel.secret),
      );
    } else if (msg?.t === 'rematch_no') {
      await this.apply(duel.declineRematch(state, seat));
    } else if (msg?.t === 'react') {
      this.react(socket, seat, msg.r, now);
    }
  }

  /** How a rematch in [state]'s room picks its questions. */
  rematchPick(state, content, now) {
    const today = turkeyDayIndex(now);
    return state.mode === 'math'
      ? (_limit, _exclude, version) =>
          pickMathQuestions(duel.randomInt, undefined, version)
      : (limit, exclude) =>
          duel.pickDuelQuestions(
            content,
            limit,
            today,
            duel.randomInt,
            duel.DUEL_LEVELS,
            exclude,
          );
  }

  /** Carries out the bot's steps that are due (bot.js). */
  async runBot(now) {
    for (let n = 0; n < 8; n++) {
      const state = await this.ctx.storage.get('state');
      const bot = state?.bot;
      if (!bot?.queue?.length || bot.queue[0].at > now) return;
      const [step, ...rest] = bot.queue;
      const after = { ...state, bot: { ...bot, queue: rest } };
      let result;
      try {
        result = await this.botStep(after, step, now);
      } catch (e) {
        console.error(e);
        result = { state: after, out: [] };
      }
      await this.apply(result);
    }
  }

  /** One bot step on [state] (its queue already without it). */
  async botStep(state, step, now) {
    const seat = state.bot.seat;
    const none = { state, out: [] };
    switch (step.do) {
      case 'lock': {
        if (state.phase !== 'question' || state.index !== step.i) return none;
        if (state.locks[seat]) return none;
        const content = await this.content(now);
        const q = duel.questionOf(content, state.questions[step.i]);
        const scale = q.math
          ? mathScale(q.unit)
          : scaleOn(content, q, turkeyDayIndex(now));
        const hit = Math.random() < state.bot.persona.hit;
        const { low, high } = bots.botInterval(q, scale, hit);
        return duel.lock(state, seat, { i: step.i, low, high }, now, content);
      }
      case 'next':
        return duel.next(state, seat, { i: step.i }, now);
      case 'react':
        return {
          state,
          out: [{ to: 1 - seat, msg: { t: 'react', seat, r: step.r } }],
        };
      case 'rematch': {
        if (state.phase !== 'over' || !state.rematch) return none;
        const content = await this.content(now);
        return duel.rematch(
          state,
          seat,
          now,
          this.rematchPick(state, content, now),
          duel.secret,
        );
      }
      case 'rematch_no':
        return duel.declineRematch(state, seat);
      default:
        return none;
    }
  }

  /** Passes a quick reaction (src/reactions.js) on to the opponent. */
  react(socket, seat, id, now) {
    const attachment = socket.deserializeAttachment() ?? {};
    const { ok, times } = allowReaction(attachment.rx, id, now);
    socket.serializeAttachment({ ...attachment, rx: times });
    if (ok) this.send([{ to: 1 - seat, msg: { t: 'react', seat, r: id } }]);
  }

  /** Closes an older connection of [seat] that has not noticed it is dead. */
  drop(seat) {
    for (const s of this.ctx.getWebSockets()) {
      if (s.deserializeAttachment()?.seat === seat) {
        s.serializeAttachment({});
        try {
          s.close(4002, 'replaced');
        } catch {
          // already closed
        }
      }
    }
  }

  async webSocketClose(socket) {
    await this.left(socket);
  }

  async webSocketError(socket) {
    await this.left(socket);
  }

  async left(socket) {
    const seat = socket.deserializeAttachment()?.seat;
    if (seat !== 0 && seat !== 1) return;
    socket.serializeAttachment({});
    const state = await this.ctx.storage.get('state');
    await this.apply(duel.leave(state, seat, Date.now()));
  }

  /**
   * Closes the connections that went silent (no network) and treats them
   * as dropped: the clock stops and the player may come back.
   */
  async checkLiveness(now) {
    for (const s of this.ctx.getWebSockets()) {
      const a = s.deserializeAttachment();
      if (!a?.hb || (a.seat !== 0 && a.seat !== 1)) continue;
      const pong = this.ctx.getWebSocketAutoResponseTimestamp(s);
      const heard = Math.max(a.at ?? 0, pong?.getTime() ?? 0);
      if (!isStale(a.at, pong?.getTime() ?? null, now)) continue;
      s.serializeAttachment({});
      try {
        s.close(4003, 'timeout');
      } catch {
        // already closed
      }
      const state = await this.ctx.storage.get('state');
      // Gone since it was last heard from: that time is given back.
      await this.apply(duel.leave(state, a.seat, now, heard));
    }
  }

  async alarm() {
    const now = Date.now();
    await this.checkLiveness(now);
    await this.runBot(now);
    const state = await this.ctx.storage.get('state');
    const due = await this.ctx.storage.get('due');
    // undefined: a room from before 'due' was kept; its alarm was the rules'.
    if (due !== undefined && (due === null || now < due)) {
      return this.schedule(state, now);
    }
    const content = state?.phase === 'question' ? await this.content(now) : null;
    const result = duel.alarm(state, now, content);
    if (result.wipe) {
      this.send(result.out);
      for (const s of this.ctx.getWebSockets()) s.close(1000, 'closed');
      await this.ctx.storage.deleteAll();
      if (state?.bot) {
        try {
          await bots.release(this.env.DB, state.bot.id);
        } catch (e) {
          console.error(e); // held until BOT_HOLD_MS runs out
        }
      }
      return;
    }
    await this.apply(result);
  }

  /** Stores the new state, sends its messages and sets the alarm. */
  async apply({ state, out, alarm }) {
    // A bot plans its next steps from what the room just said.
    if (state?.bot) state = { ...state, bot: bots.plan(state.bot, out, Date.now()) };
    if (state) await this.ctx.storage.put('state', state);
    this.send(out);
    if (alarm !== undefined) await this.ctx.storage.put('due', alarm);
    await this.schedule(state ?? (await this.ctx.storage.get('state')));
    if (ranked.counts(state)) await this.rate(state);
  }

  /**
   * A ranked duel just ended: records it for the monthly table and tells
   * both players their new rating ({t: 'rated', ratings: [{before,
   * after}] by seat}; older apps ignore it). Marked first, so it is
   * recorded once; a failed write is lost rather than counted twice.
   */
  async rate(state) {
    await this.ctx.storage.put('state', { ...state, rated: true });
    try {
      const ratings = await ranked.record(this.env.DB, state, Date.now());
      if (ratings) this.send([{ to: 'all', msg: { t: 'rated', ratings } }]);
    } catch (e) {
      console.error(e);
    }
  }

  /** The alarm: the rules' time, or sooner for a liveness check. */
  async schedule(state, now = Date.now()) {
    const due = (await this.ctx.storage.get('due')) ?? null;
    const watched = this.ctx
      .getWebSockets()
      .some((s) => s.deserializeAttachment()?.hb);
    const every = watched
      ? duel.watchEvery(state, { play: CHECK_MS, idle: IDLE_CHECK_MS })
      : null;
    let at = nextAlarm(due, every, now);
    const botAt = bots.nextDue(state?.bot);
    if (botAt !== null) at = at === null ? botAt : Math.min(at, botAt);
    if (at === null) await this.ctx.storage.deleteAlarm();
    else await this.ctx.storage.setAlarm(at);
  }

  send(out) {
    if (!out?.length) return;
    const sockets = this.ctx.getWebSockets();
    for (const { to, msg } of out) {
      const text = JSON.stringify(msg);
      for (const s of sockets) {
        const seat = s.deserializeAttachment()?.seat;
        if (seat === undefined) continue;
        if (to === 'all' || to === seat) {
          try {
            s.send(text);
          } catch {
            // closing; webSocketClose handles it
          }
        }
      }
    }
  }
}
