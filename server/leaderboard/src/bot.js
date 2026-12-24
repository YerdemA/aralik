// Duel bots (2026-12-06): an opponent for a player who waits alone in the
// random-opponent lobby.
//
// After BOT_AFTER_MS of waiting the lobby rolls once a second: 1 % at
// first, BOT_STEP more every second, at most BOT_MAX_CHANCE (botChance). When the roll comes up,
// a free bot is taken (busy_until in the past), or a new one is made when
// none is free, and the lobby opens a room with the bot already in seat 0.
// The app joins it like any random room and cannot tell the difference: the
// bot is a seat without a socket, and the room plays it from its alarm.
//
// Each bot keeps its name, mascot and character (persona) for good, so it
// plays the same way whoever meets it; it has a players row too, so its
// name stays unique and it shows on the monthly duel table like everyone.
// A persona sets:
//   hit       the share of its intervals that hold the answer
//   react     after its own hit / miss: the chance to react and the
//             reactions' weights ([[id, weight], …], reactions.js ids)
//   rematch   after a win / a loss (a draw counts as a loss): the chance to
//             ask for a rematch and to accept one
//   v         3 since the hit rates were cut to five sixths of the first
//             ones (2026-12-06; two thirds for a moment, v 2, too few;
//             migrations/0008_bot_hit.sql cuts the bots made before);
//             4 since they were cut by 27 % more, to 0.73 of v 3
//             (2026-12-16, migrations/0009_bot_hit_27.sql)
// No chance is 0 or above 0.9.
//
// Pure functions first (tested), then the D1 queries.

import { cleanNickname, isBlocked, nicknameKey } from './nickname.js';
import { cleanLook } from './look.js';
import { isHit, scaleOf } from './scoring.js';
import { MATH_VERSION } from './math.js';

/** No bot before a player has waited this long. */
export const BOT_AFTER_MS = 10_000;
export const BOT_FIRST_CHANCE = 0.01;
export const BOT_STEP = 0.06;
/** A roll is never surer than this, however long the wait. */
export const BOT_MAX_CHANCE = 0.75;
/** How long a bot is held for a room (freed earlier when the room closes). */
export const BOT_HOLD_MS = 30 * 60_000;

/**
 * The chance that a roll after [waitedMs] of waiting brings a bot: 0 up to
 * BOT_AFTER_MS, then 1 % in the first second after it, 6 % more each
 * second (7 %, 13 %, …), at most BOT_MAX_CHANCE.
 */
export function botChance(waitedMs) {
  const seconds = Math.floor(waitedMs / 1000);
  const step = seconds - Math.floor(BOT_AFTER_MS / 1000) - 1;
  if (step < 0) return 0;
  return Math.min(BOT_MAX_CHANCE, BOT_FIRST_CHANCE + BOT_STEP * step);
}

// --- Personas ---

/** The three bots made by hand; the rest are made by randomPersona. */
export const SEED_BOTS = [
  {
    // Çirkef: shows off after a hit, sulks in silence after a miss, wants
    // revenge when beaten.
    id: '7f3c2a91-5d4e-4b8a-9c61-2e0f8d5a4b17',
    nickname: 'Kral_Tolga',
    // Man, light skin, no beard, handlebar moustache, curly black hair,
    // aviator sunglasses.
    look: '003310041',
    persona: {
      type: 'cirkef',
      v: 4,
      hit: 0.18,
      react: {
        hit: { p: 0.5, pick: [['laugh', 1], ['easy', 1]] },
        miss: { p: 0, pick: [] },
      },
      rematch: {
        won: { ask: 0.15, accept: 0.35 },
        lost: { ask: 0.75, accept: 0.8 },
      },
    },
  },
  {
    // Efendi: modest when right, congratulates when wrong, never turns a
    // rematch down lightly.
    id: 'b8e41f06-2c7a-4d93-a5f2-61c9e07d3a58',
    nickname: 'Selim Bey',
    // Man, medium skin, short beard, classic moustache, fez, round eyes,
    // monocle, brown hair.
    look: '012101152',
    persona: {
      type: 'efendi',
      v: 4,
      hit: 0.28,
      react: {
        hit: { p: 0.35, pick: [['wow', 1], ['close', 1]] },
        miss: {
          p: 0.28,
          pick: [['congrats', 4], ['lucky', 3], ['sad', 3]],
        },
      },
      rematch: {
        won: { ask: 0.2, accept: 0.75 },
        lost: { ask: 0.4, accept: 0.65 },
      },
    },
  },
  {
    // Klasik: an ordinary player, a little of everything.
    id: '4d9a7c3e-8f15-4e62-b07d-93a5c1f2e864',
    nickname: 'Ece.K',
    // Woman, medium skin, long brown hair, round gold glasses.
    look: '110020012',
    persona: {
      type: 'klasik',
      v: 4,
      hit: 0.42,
      react: {
        hit: { p: 0.2, pick: [['laugh', 4], ['easy', 3], ['wow', 3]] },
        miss: {
          p: 0.2,
          pick: [['angry', 1], ['sad', 1], ['close', 1], ['congrats', 1]],
        },
      },
      rematch: {
        won: { ask: 0.25, accept: 0.4 },
        lost: { ask: 0.25, accept: 0.4 },
      },
    },
  },
];

/** Reactions that fit after one's own hit, and after a miss. */
const AFTER_HIT = ['laugh', 'wow', 'easy', 'close', 'lucky'];
const AFTER_MISS = ['angry', 'sad', 'close', 'congrats', 'lucky'];

const between = (rng, lo, hi) => lo + (hi - lo) * rng();
const chance = (rng, lo, hi) => Math.round(between(rng, lo, hi) * 100) / 100;

function shuffled(list, rng) {
  const out = [...list];
  for (let i = out.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}

function randomPick(list, rng) {
  const count = 2 + Math.floor(rng() * 3); // 2–4 reactions
  return shuffled(list, rng)
    .slice(0, count)
    .map((id) => [id, 1 + Math.floor(rng() * 4)]);
}

/**
 * A new bot's character: every chance between 5 % and 85 %; the hit rate
 * 15–49 % (0.73 of v 3's 21–67 %, itself five sixths of the first
 * 25–80 %: the bots won too often).
 */
export function randomPersona(rng = Math.random) {
  return {
    type: 'random',
    v: 4,
    hit: chance(rng, 0.15, 0.49),
    react: {
      hit: { p: chance(rng, 0.05, 0.6), pick: randomPick(AFTER_HIT, rng) },
      miss: { p: chance(rng, 0.05, 0.6), pick: randomPick(AFTER_MISS, rng) },
    },
    rematch: {
      won: { ask: chance(rng, 0.1, 0.85), accept: chance(rng, 0.1, 0.85) },
      lost: { ask: chance(rng, 0.1, 0.85), accept: chance(rng, 0.1, 0.85) },
    },
  };
}

// Names that read like a real player's: a first name, sometimes with an
// initial, a surname-ish tail or a number.
const MEN = [
  'Mert', 'Emre', 'Burak', 'Can', 'Kerem', 'Onur', 'Barış', 'Tolga', 'Umut',
  'Serkan', 'Oğuz', 'Deniz', 'Kaan', 'Arda', 'Efe', 'Furkan', 'Halil', 'Murat',
  'Yiğit', 'Berk', 'Cem', 'Alper', 'Hakan', 'Volkan', 'Sinan', 'Ozan', 'Eren',
];
const WOMEN = [
  'Elif', 'Zeynep', 'Selin', 'Merve', 'Ayşe', 'Ece', 'Derya', 'Gizem', 'Buse',
  'İrem', 'Ceren', 'Nazlı', 'Pınar', 'Esra', 'Tuğba', 'Melis', 'Defne', 'Aslı',
  'Damla', 'Seda', 'Gamze', 'Büşra', 'Ezgi', 'Dilara', 'Sena', 'İlayda',
];
const TAILS = ['Y', 'K', 'T', 'A', 'S', 'D', 'B', 'Ç', 'Ö', 'E'];

/** A random player-like nickname for a man or a woman (may be taken). */
export function randomNickname(woman, rng = Math.random) {
  const names = woman ? WOMEN : MEN;
  const first = names[Math.floor(rng() * names.length)];
  const tail = TAILS[Math.floor(rng() * TAILS.length)];
  const number = 10 + Math.floor(rng() * 90);
  const forms = [
    () => first,
    () => `${first}.${tail}`,
    () => `${first}${tail}`,
    () => `${first}${number}`,
    () => `${first.toLocaleLowerCase('tr')}_${number}`,
    () => `${first.toLocaleLowerCase('tr')}${tail.toLocaleLowerCase('tr')}`,
  ];
  return cleanNickname(forms[Math.floor(rng() * forms.length)]());
}

/**
 * A random mascot code (look.js): beard and moustache only for men, a hat
 * and glasses now and then.
 */
export function randomLook(rng = Math.random) {
  const pick = (n) => Math.floor(rng() * n);
  const woman = rng() < 0.4;
  const digits = [
    woman ? 1 : 0,
    pick(3),
    woman || rng() < 0.4 ? 0 : 1 + pick(4),
    woman || rng() < 0.4 ? 0 : 1 + pick(4),
    pick(4),
    rng() < 0.8 ? 0 : 1 + pick(3),
    pick(4),
    rng() < 0.55 ? 0 : 1 + pick(5),
    pick(5),
  ];
  return cleanLook(digits.join(''));
}

/** Whether [look] is a woman's mascot. */
export function isWomanLook(look) {
  return look?.[0] === '1';
}

// --- Playing ---

/** One of [pick] ([[id, weight], …]) by weight, or null. */
export function weighted(pick, rng = Math.random) {
  const total = (pick ?? []).reduce((s, [, w]) => s + w, 0);
  if (total <= 0) return null;
  let roll = rng() * total;
  for (const [id, w] of pick) {
    roll -= w;
    if (roll < 0) return id;
  }
  return pick.at(-1)[0];
}

/** [value] rounded to two significant digits, as a player would type it. */
function roundish(value) {
  if (value < 100) return Math.round(value);
  const unit = 10 ** (Math.floor(Math.log10(value)) - 1);
  return Math.round(value / unit) * unit;
}

/**
 * The interval the bot locks for question [q] (answer, kind, unit) under
 * [scale] (null: the first rule's widths), holding the answer when [hit].
 * Its width is a random part of the widest slider interval; where the
 * answer falls in it (or how far outside) is random too.
 */
export function botInterval(q, scale, hit, rng = Math.random) {
  const s = scale ?? scaleOf(q.kind, q.category, q.answer, q.unit);
  const share = between(rng, 0.25, 0.8);
  const answer = q.answer;
  let low;
  let high;
  if (q.kind === 'magnitude' && !(s.linearHalf > 0)) {
    const maxFactor = s.maxFactor > 1 ? s.maxFactor : 10;
    const width = 2 * Math.log(maxFactor) * share; // natural log
    const x = Math.log(Math.max(answer, 1));
    let from;
    if (hit) {
      from = x - width * between(rng, 0.15, 0.85);
    } else {
      // Misses are mostly near ones, as a player's are (a miss costs 20 ×
      // its distance, so a far one would always hit the floor).
      const gap = width * between(rng, 0.02, 0.2);
      from = rng() < 0.5 ? x + gap : x - gap - width;
    }
    low = Math.max(1, roundish(Math.exp(from)));
    high = Math.max(low, roundish(Math.exp(from + width)));
  } else {
    const half = s.linearHalf > 0 ? s.linearHalf : s.maxYearHalf || 50;
    const width = Math.max(1, Math.round(2 * half * share));
    let from;
    if (hit) {
      from = answer - width * between(rng, 0.15, 0.85);
    } else {
      const gap = Math.max(1, width * between(rng, 0.02, 0.2));
      from = rng() < 0.5 ? answer + gap : answer - gap - width;
    }
    low = Math.round(from);
    high = low + width;
    if (q.kind === 'magnitude') {
      // Percentages and other linear magnitudes: whole numbers, at least 1.
      const top = q.unit === '%' ? 100 : Infinity;
      low = Math.min(Math.max(1, low), top);
      high = Math.min(Math.max(low, high), top);
    }
  }
  return fixHit(q, low, high, hit);
}

/** Moves [low]–[high] so it holds the answer exactly when [hit] says. */
function fixHit(q, low, high, hit) {
  const a = q.answer;
  const floor = q.kind === 'magnitude' ? 1 : -Infinity;
  if (hit && !isHit(low, high, a)) {
    low = Math.min(low, Math.floor(a));
    high = Math.max(high, Math.ceil(a));
  } else if (!hit && isHit(low, high, a)) {
    const width = high - low;
    if (Math.ceil(a) + 1 + width <= (q.unit === '%' ? 100 : Infinity)) {
      low = Math.floor(a) + 1;
      high = low + width;
    } else {
      high = Math.ceil(a) - 1;
      low = Math.max(floor, high - width);
    }
    // No room below or above (an answer of 1, or 100 %): it stays a hit.
    if (high < low || isHit(low, high, a)) return clampBounds(q, low, high);
  }
  return clampBounds(q, low, high);
}

function clampBounds(q, low, high) {
  if (q.kind === 'magnitude') {
    low = Math.max(1, low);
    high = Math.max(low, high);
  }
  return { low: Math.round(low), high: Math.round(high) };
}

/** When the bot locks a question of [ms]: after 25–80 % of it. */
export function lockDelay(ms, rng = Math.random) {
  return Math.round(ms * between(rng, 0.25, 0.8));
}

/**
 * The bot's next steps after the room sent [out] (its messages, as duel.js
 * returns them) at [now]. [bot] is the room state's bot: {seat, id,
 * persona, queue}; queue holds [{at, do, …}] sorted by time:
 *   {do: 'lock', i}          lock question i (the interval is made then)
 *   {do: 'next', i}          ready for the question after i
 *   {do: 'react', r}         send reaction r
 *   {do: 'rematch'}          ask for (or accept) a rematch
 *   {do: 'rematch_no'}       turn the rematch down
 * Returns the new bot (the old one is never changed).
 */
export function plan(bot, out, now, rng = Math.random) {
  let queue = [...(bot.queue ?? [])];
  const add = (step) => {
    queue.push(step);
  };
  const { persona, seat } = bot;
  for (const { to, msg } of out ?? []) {
    if (to !== 'all' && to !== seat) continue;
    switch (msg?.t) {
      case 'start':
        // A new round: whatever was planned for the last one is void.
        queue = [];
        break;
      case 'question':
        queue = queue.filter((s) => s.do !== 'lock');
        add({ at: now + lockDelay(msg.ms, rng), do: 'lock', i: msg.i });
        break;
      case 'reveal': {
        const hit = Boolean(msg.results?.[seat]?.hit);
        const mood = hit ? persona.react?.hit : persona.react?.miss;
        if (mood && rng() < mood.p) {
          const r = weighted(mood.pick, rng);
          if (r) add({ at: now + Math.round(between(rng, 800, 2500)), do: 'react', r });
        }
        if (msg.ms) {
          add({ at: now + Math.round(between(rng, 3000, 7000)), do: 'next', i: msg.i });
        }
        break;
      }
      case 'end': {
        if (!msg.rematch) break;
        const won = msg.winner === seat;
        const odds = won ? persona.rematch?.won : persona.rematch?.lost;
        if (odds && rng() < odds.ask) {
          add({ at: now + Math.round(between(rng, 3000, 7000)), do: 'rematch' });
        }
        // Remembered for when the other player asks.
        bot = { ...bot, won };
        break;
      }
      case 'rematch': {
        if (msg.seat === seat) break;
        if (queue.some((s) => s.do === 'rematch' || s.do === 'rematch_no')) break;
        const odds = bot.won ? persona.rematch?.won : persona.rematch?.lost;
        const yes = Boolean(odds) && rng() < odds.accept;
        add({
          at: now + Math.round(between(rng, 1500, 4000)),
          do: yes ? 'rematch' : 'rematch_no',
        });
        break;
      }
      case 'rematch_no':
        queue = queue.filter((s) => s.do !== 'rematch' && s.do !== 'rematch_no');
        break;
      default:
        break;
    }
  }
  queue.sort((a, b) => a.at - b.at);
  return { ...bot, queue };
}

/** When the bot's next step is due, or null. */
export function nextDue(bot) {
  return bot?.queue?.length ? bot.queue[0].at : null;
}

/** The bot as a duel.join player. */
export function botPlayer(row, token) {
  return {
    name: row.nickname,
    // Plays whatever the app holds: the smaller bank is the app's.
    bank: Number.MAX_SAFE_INTEGER,
    look: cleanLook(row.look),
    pid: row.id,
    token,
    rematch: true,
    math: true,
    mathVersion: MATH_VERSION,
  };
}

// --- D1 ---

function parsePersona(raw) {
  try {
    const p = JSON.parse(raw);
    return p && typeof p === 'object' ? p : null;
  } catch {
    return null;
  }
}

/** Adds the hand-made bots once (a name already taken by a player is skipped). */
export async function seed(db, now = Date.now()) {
  for (const b of SEED_BOTS) {
    const known = await db
      .prepare('SELECT 1 FROM bots WHERE id = ?')
      .bind(b.id)
      .first();
    if (known) continue;
    const taken = await db
      .prepare('SELECT 1 FROM players WHERE nickname_key = ?')
      .bind(nicknameKey(b.nickname))
      .first();
    if (taken) continue;
    await insertBot(db, b, now);
  }
}

async function insertBot(db, { id, nickname, look, persona }, now) {
  await db.batch([
    db
      .prepare(
        // token_hash 'bot' is no SHA-256: nobody can sign in as a bot.
        'INSERT INTO players (id, token_hash, nickname, nickname_key, created_at) VALUES (?, ?, ?, ?, ?)',
      )
      .bind(id, 'bot', nickname, nicknameKey(nickname), now),
    db
      .prepare(
        'INSERT INTO bots (id, nickname, look, persona, busy_until, created_at) VALUES (?, ?, ?, ?, 0, ?)',
      )
      .bind(id, nickname, look, JSON.stringify(persona), now),
  ]);
}

/** Makes a new bot with a free name; null if no name turned up. */
export async function create(db, now = Date.now(), rng = Math.random) {
  const look = randomLook(rng);
  for (let attempt = 0; attempt < 12; attempt++) {
    const nickname = randomNickname(isWomanLook(look), rng);
    if (!nickname) continue;
    const key = nicknameKey(nickname);
    if (isBlocked(key)) continue;
    const taken = await db
      .prepare(
        `SELECT 1 FROM players WHERE nickname_key = ?1
          UNION SELECT 1 FROM banned_names WHERE name_key = ?1`,
      )
      .bind(key)
      .first();
    if (taken) continue;
    const bot = {
      id: crypto.randomUUID(),
      nickname,
      look,
      persona: randomPersona(rng),
    };
    try {
      await insertBot(db, bot, now);
    } catch {
      continue; // taken meanwhile
    }
    return bot;
  }
  return null;
}

/**
 * Takes a free bot at random (made when none is free) and holds it for a
 * room: {id, nickname, look, persona}, or null.
 */
export async function claim(db, now = Date.now(), rng = Math.random) {
  await seed(db, now);
  const { results } = await db
    .prepare(
      `SELECT b.id, b.nickname, b.look, b.persona FROM bots b
         JOIN players p ON p.id = b.id
        WHERE b.busy_until < ? AND p.hidden = 0`,
    )
    .bind(now)
    .all();
  let bot = null;
  if (results.length > 0) {
    const row = results[Math.floor(rng() * results.length)];
    const persona = parsePersona(row.persona);
    if (persona) bot = { ...row, persona };
  }
  bot ??= await create(db, now, rng);
  if (!bot) return null;
  await db
    .prepare('UPDATE bots SET busy_until = ? WHERE id = ?')
    .bind(now + BOT_HOLD_MS, bot.id)
    .run();
  return bot;
}

/** The bot's room closed: it may play again. */
export async function release(db, id) {
  await db.prepare('UPDATE bots SET busy_until = 0 WHERE id = ?').bind(id).run();
}
