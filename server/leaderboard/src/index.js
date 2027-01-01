// Kabaca daily leaderboard: a Cloudflare Worker with a D1 database.
//
// Joining is optional and needs only a nickname. The app keeps a random
// id and a secret token; the server stores the token's SHA-256 only.
// Scores are computed here from the published questions, never taken from
// the app.
//
// One account per device: the app sends a device key (a hash of Android's
// per-app device id, which survives reinstalling and clearing the app's
// data). The server keeps only its salted hash. Registering again from the
// same device restores that account, and a device can send each day once,
// whatever account it uses. Each day has its own board, so it starts empty when the
// day's questions change.
//
//   POST /v1/register  {nickname, device}            → {id, token, nickname, restored}
//   POST /v1/rename    {id, token, nickname}         → {nickname}
//   POST /v1/submit    {id, token, day, answers[5], device, look}
//                                                    → {points, hits, rank, players}
//   GET  /v1/day/{n}?player={id}                     → board of day n
//   GET  /v1/day/{n}/stats                           → how everyone did on
//      day n, without names: points and how many had them, and the share
//      that hit each question (community)
//   GET  /v1/archive                                 → last week's day
//      leaders and last month's duel podiums (archive.js)
//   GET  /v1/awards?year=YYYY&player={id}            → "Yılın Enleri": a
//      year's winners and the player's own medals (awards.js)
//   GET  /v1/firsts?player={id}                     → {firsts}: how many
//      closed days the player finished first (awards.js)
//   GET  /v1/profile?name={nickname}                 → what others see of a
//      player: mascot, medals, badges and statistics, or only the mascot
//      when the profile is hidden (profiles.js)
//   POST /v1/profile   {id, token, look, badges, stats, hidden?} → {hidden}
//   POST /v1/delete    {id, token}                   → {deleted: true}
//   POST /v1/device    {device}                      → {account, days}
//      Asked on launch by an app without an account (e.g. its data was
//      cleared): this device's account (with a new token) or null, and the
//      days it already sent, so the app does not offer them again. Nothing
//      is stored for a device that never joined.
//
// The player's progress, to go on on another phone (backup.js). Each body
// also has {device, player?: {id, token}}; `own` is the backup of the phone
// that takes another one over:
//   POST /v1/backup/save    {id, key, code, format, data, summary} → {saved_at}
//   POST /v1/backup/status  {backup?: {id, key}}     → {backup: ok|moved|gone|null,
//      elsewhere, can_undo?}
//   POST /v1/backup/peek    {from: {code}|{backup}|{device: true}}
//                                                    → {summary, saved_at, format, account}
//   POST /v1/backup/claim   {from, key, code, format, own?}
//                                                    → {id, data, format, saved_at, account}
//   POST /v1/backup/undo    {backup: {id, key}, key, code, own?} → as claim
//   POST /v1/backup/account {}                       → {account}
//   POST /v1/backup/delete  {id, key}                → {deleted: true}
//
// Real-time duels (no account needed; see duel.js for the protocol):
//   POST /v1/duel/rooms                              → {code}
//   GET  /v1/duel/rooms/{code}?v=1&name=…&bank=N     WebSocket to the room
//   GET  /v1/duel/random?v=1&name=…&bank=N           WebSocket to the lobby
//      A random opponent's room counts for the monthly table when both
//      apps send their leaderboard account (?pid=…&ptok=…; ranked.js).
//   GET  /v1/duel/ranked?mode=bank|math&month=YYYYMM&player=ID
//                                                    → the monthly table
//   POST /v1/tournament/rooms                        → {code}  (tournament.js)
//   GET  /v1/tournament/rooms/{code}?v=1&name=…&bank=N  WebSocket to the room
//
// Reports (App Store guideline 1.2: names other players see):
//   POST /v1/report    {name, place}                 → {ok: true}
//      Anyone may report a name seen on the board, in a duel or in a
//      tournament. One report per reporter (a salted hash of the IP, kept 30
//      days) and name counts; at REPORT_HIDE_AT the name is hidden from the
//      board for everyone else until reviewed (/admin, or scripts/admin.mjs: reports,
//      ban, unban). A banned name cannot be taken, nor used in duels or
//      tournaments.
//
//   POST /v1/question-report {question, reason}      → {ok: true}
//      "Bu soruda hata var": a question id and one of four fixed reasons (no
//      free text). One per reporter and question, kept 30 days; read in the
//      moderation panel.
//
// Moderation panel (admin.js): GET /admin on this host, its API under
// /v1/admin/, both 404 unless the ADMIN_TOKEN secret is set.

import { LANDING_HOSTS, landing } from './landing.js';
import {
  acceptsDay,
  readableDay,
  turkeyDayIndex,
  QUESTIONS_PER_DAY,
} from './days.js';
import { isDailySet, loadContent, scaleOn } from './content.js';
import { cleanNickname, isBlocked, nicknameKey } from './nickname.js';
import { isHit, scoreFor, validBound } from './scoring.js';
import { normalizeRoomCode } from './duel.js';
import { openRoom, roomStub } from './rooms.js';
import * as admin from './admin.js';
import { overview } from './admin_stats.js';
import { appOf, countUse, noteApp } from './platform.js';
import * as ranked from './ranked.js';
import * as backup from './backup.js';
import { HttpError, randomToken, sha256 } from './util.js';
import { archive } from './archive.js';
import { awards, firstsOf, settle } from './awards.js';
import { profileOf, saveProfile } from './profiles.js';
import { cleanLook } from './look.js';
import { REWARD_MAX_AGE_MS, verifyCallback } from './reward.js';

const DEFAULTS = {
  CONTENT_BASE: 'https://yerdema.github.io/aralik/content/',
  // Until this many players have joined, the board shows the top 10;
  // from then on the top 50.
  FULL_BOARD_AT: '100',
  SMALL_BOARD: '10',
  FULL_BOARD: '50',
  // New nicknames per IP address per hour.
  REGISTER_LIMIT: '5',
  // '1' refuses apps that send no device key (older than 1.0.3).
  REQUIRE_DEVICE: '0',
  // Days between two nickname changes.
  RENAME_DAYS: '3',
  // A day's score at or above this is marked suspect for a look
  // (scripts/admin.mjs); honest play rarely gets there.
  SUSPECT_POINTS: '470',
  // Seconds a day's board may be served from the edge cache.
  BOARD_CACHE_SECONDS: '30',
  // Different reporters within REPORT_DAYS after which a name is hidden
  // from the board until reviewed.
  REPORT_HIDE_AT: '3',
  // Below this many players a day's statistics stay hidden: a percentage
  // of a handful says nothing, and could tell one player's result.
  COMMUNITY_MIN: '10',
};

/** Reports of the last REPORT_DAYS count towards hiding a name. */
const REPORT_DAYS = 7;
/** Reports are kept longer, for the fortnightly review. */
const REPORT_KEEP_DAYS = 30;
/** The panel's log of moderation. */
const LOG_DAYS = 180;
const REPORT_PLACES = new Set(['board', 'duel', 'tournament']);

const QUESTION_REPORT_DAYS = 30;
const QUESTION_REASONS = new Set(['answer', 'unclear', 'outdated', 'typo']);

const HOUR_MS = 60 * 60 * 1000;
/**
 * How long the archive is served from the edge cache. Short, because a new
 * name or mascot only clears the cache of the data centre it reached.
 */
const ARCHIVE_CACHE_SECONDS = 60;
const MAX_BODY_BYTES = 4096;

/**
 * Per-IP limit for requests that cost the server without an account:
 * opening duel rooms, joining them and the random lobby. Cloudflare's
 * rate limiting binding (wrangler.toml, DUEL_LIMITER); without it (tests,
 * local dev) nothing is limited.
 */
async function limitDuel(request, env) {
  await limit(request, env, 'duel');
}

/** The same limit, counted apart for each [kind] of request. */
async function limit(request, env, kind) {
  if (!env.DUEL_LIMITER) return;
  const ip = request.headers.get('cf-connecting-ip') ?? 'unknown';
  const { success } = await env.DUEL_LIMITER.limit({ key: `${kind}:${ip}` });
  if (!success) throw new HttpError(429, 'rate_limited');
}

function json(status, body, cache = 'no-store') {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': cache,
    },
  });
}

function setting(env, name) {
  return Number(env[name] ?? DEFAULTS[name]);
}

async function readBody(request, maxBytes = MAX_BODY_BYTES) {
  const text = await request.text();
  if (text.length > maxBytes) throw new HttpError(413, 'too_large');
  try {
    const body = JSON.parse(text);
    if (body && typeof body === 'object' && !Array.isArray(body)) return body;
  } catch {
    // fall through
  }
  throw new HttpError(400, 'bad_request');
}

/** The player behind {id, token}, or a 401. */
async function authenticate(db, body) {
  if (typeof body.id !== 'string' || typeof body.token !== 'string') {
    throw new HttpError(401, 'unauthorized');
  }
  const player = await db
    .prepare(
      'SELECT id, nickname, token_hash, device_hash, renamed_at FROM players WHERE id = ?',
    )
    .bind(body.id)
    .first();
  if (!player || player.token_hash !== (await sha256(body.token))) {
    throw new HttpError(401, 'unauthorized');
  }
  return player;
}

/**
 * The stored hash of the app's device key, null when the app sent none
 * (apps older than 1.0.3). Throws on a malformed key.
 */
async function deviceHash(env, raw) {
  if (raw === undefined || raw === null) {
    if (setting(env, 'REQUIRE_DEVICE') === 1) {
      throw new HttpError(426, 'update_required');
    }
    return null;
  }
  if (typeof raw !== 'string' || !/^[0-9a-f]{64}$/.test(raw)) {
    throw new HttpError(400, 'bad_device');
  }
  return sha256(`${env.DEVICE_SALT ?? env.IP_SALT ?? 'kabaca'}:device:${raw}`);
}

/** Whether the moderator banned the name with [key] (scripts/admin.mjs). */
async function isBanned(db, key) {
  const row = await db
    .prepare('SELECT 1 AS b FROM banned_names WHERE name_key = ?')
    .bind(key)
    .first();
  return row !== null;
}

/**
 * A banned name asking to play a duel or a tournament gets the room's own
 * refusal (`blocked_name`), so every app version shows it. Null lets the
 * request through.
 */
async function refuseBanned(request, env) {
  const raw = new URL(request.url).searchParams.get('name');
  const name = raw ? cleanNickname(raw) : null;
  if (!name || !env.DB || !(await isBanned(env.DB, nicknameKey(name)))) {
    return null;
  }
  const [client, server] = Object.values(new WebSocketPair());
  server.accept();
  server.send(JSON.stringify({ t: 'error', code: 'blocked_name' }));
  server.close(4000, 'blocked_name');
  return new Response(null, { status: 101, webSocket: client });
}

/** Whether the moderator ignores this reporter; they are not told. */
async function isMuted(db, reporter) {
  const row = await db
    .prepare('SELECT 1 AS m FROM muted_reporters WHERE reporter = ?')
    .bind(reporter)
    .first();
  return row !== null;
}

async function report(request, env, now) {
  await limitDuel(request, env);
  const body = await readBody(request);
  const name = typeof body.name === 'string' ? cleanNickname(body.name) : null;
  if (!name || !REPORT_PLACES.has(body.place)) {
    throw new HttpError(400, 'bad_request');
  }
  const key = nicknameKey(name);
  const ip = request.headers.get('cf-connecting-ip') ?? 'unknown';
  const reporter = await sha256(`${env.IP_SALT ?? 'kabaca'}:report:${ip}`);
  const db = env.DB;
  if (await isMuted(db, reporter)) return json(200, { ok: true });
  const { platform, build } = appOf(request);
  await db
    .prepare(
      `INSERT INTO reports (name_key, nickname, place, reporter, at, platform, app_build)
         VALUES (?, ?, ?, ?, ?, ?, ?)
       ON CONFLICT (name_key, reporter) DO UPDATE SET place = excluded.place, at = excluded.at,
         platform = excluded.platform, app_build = excluded.app_build`,
    )
    .bind(key, name, body.place, reporter, now, platform, build)
    .run();
  const { n } = await db
    .prepare('SELECT COUNT(*) AS n FROM reports WHERE name_key = ? AND at >= ?')
    .bind(key, now - REPORT_DAYS * 24 * HOUR_MS)
    .first();
  if (n >= setting(env, 'REPORT_HIDE_AT')) {
    await db
      .prepare('UPDATE players SET hidden = 1 WHERE nickname_key = ?')
      .bind(key)
      .run();
  }
  return json(200, { ok: true });
}

async function reportQuestion(request, env, now) {
  await limitDuel(request, env);
  const body = await readBody(request);
  // Bank ids (q0001) and generated ones (dist:Q1:Q2, math:carpma:2:123).
  if (
    typeof body.question !== 'string' ||
    !/^[A-Za-z0-9_:.-]{1,80}$/.test(body.question) ||
    !QUESTION_REASONS.has(body.reason)
  ) {
    throw new HttpError(400, 'bad_request');
  }
  const ip = request.headers.get('cf-connecting-ip') ?? 'unknown';
  const reporter = await sha256(`${env.IP_SALT ?? 'kabaca'}:report:${ip}`);
  if (await isMuted(env.DB, reporter)) return json(200, { ok: true });
  const { platform, build } = appOf(request);
  await env.DB.prepare(
    `INSERT INTO question_reports (question_id, reason, reporter, at, platform, app_build)
       VALUES (?, ?, ?, ?, ?, ?)
     ON CONFLICT (question_id, reporter) DO UPDATE SET reason = excluded.reason, at = excluded.at,
       platform = excluded.platform, app_build = excluded.app_build`,
  )
    .bind(body.question, body.reason, reporter, now, platform, build)
    .run();
  return json(200, { ok: true });
}

/** A valid, free nickname as {name, key}; throws otherwise. */
async function checkNickname(db, raw, exceptId = null) {
  const name = cleanNickname(raw);
  if (!name) throw new HttpError(400, 'invalid_nickname');
  const key = nicknameKey(name);
  if (isBlocked(key) || (await isBanned(db, key))) {
    throw new HttpError(400, 'blocked_nickname');
  }
  const owner = await db
    .prepare('SELECT id FROM players WHERE nickname_key = ?')
    .bind(key)
    .first();
  if (owner && owner.id !== exceptId) {
    throw new HttpError(409, 'nickname_taken');
  }
  return { name, key };
}

async function register(request, env, now) {
  const body = await readBody(request);
  const db = env.DB;
  const device = await deviceHash(env, body.device);

  // This device already has an account (the app was reinstalled or its
  // data cleared): hand it back with a new token instead of a new one.
  if (device) {
    const owner = await db
      .prepare('SELECT id, nickname FROM players WHERE device_hash = ?')
      .bind(device)
      .first();
    if (owner) {
      const token = randomToken();
      await db
        .prepare('UPDATE players SET token_hash = ? WHERE id = ?')
        .bind(await sha256(token), owner.id)
        .run();
      await noteApp(db, request, owner.id);
      return json(200, {
        id: owner.id,
        token,
        nickname: owner.nickname,
        restored: true,
      });
    }
  }

  const ip = request.headers.get('cf-connecting-ip') ?? 'unknown';
  const ipHash = await sha256(`${env.IP_SALT ?? 'kabaca'}:${ip}`);
  await db
    .prepare('DELETE FROM register_log WHERE at < ?')
    .bind(now - 24 * HOUR_MS)
    .run();
  const recent = await db
    .prepare(
      'SELECT COUNT(*) AS n FROM register_log WHERE ip_hash = ? AND at >= ?',
    )
    .bind(ipHash, now - HOUR_MS)
    .first();
  if (recent.n >= setting(env, 'REGISTER_LIMIT')) {
    throw new HttpError(429, 'rate_limited');
  }

  const { name, key } = await checkNickname(db, body.nickname);
  const id = crypto.randomUUID();
  const token = randomToken();
  try {
    await db.batch([
      db
        .prepare(
          'INSERT INTO players (id, token_hash, nickname, nickname_key, created_at, device_hash) VALUES (?, ?, ?, ?, ?, ?)',
        )
        .bind(id, await sha256(token), name, key, now, device),
      db
        .prepare('INSERT INTO register_log (ip_hash, at) VALUES (?, ?)')
        .bind(ipHash, now),
    ]);
  } catch (e) {
    if (String(e).includes('UNIQUE')) throw new HttpError(409, 'nickname_taken');
    throw e;
  }
  await noteApp(db, request, id);
  return json(201, { id, token, nickname: name, restored: false });
}

async function rename(request, env, now) {
  const body = await readBody(request);
  const player = await authenticate(env.DB, body);
  const { name, key } = await checkNickname(env.DB, body.nickname, player.id);
  if (name === player.nickname) return json(200, { nickname: name });
  // One change per RENAME_DAYS: no cycling names past the filter, no
  // grabbing other players' names.
  const wait = setting(env, 'RENAME_DAYS') * 24 * HOUR_MS;
  if (player.renamed_at !== null && now - player.renamed_at < wait) {
    throw new HttpError(429, 'rename_wait', {
      retry_at: player.renamed_at + wait,
    });
  }
  await env.DB.prepare(
    'UPDATE players SET nickname = ?, nickname_key = ?, renamed_at = ? WHERE id = ?',
  )
    .bind(name, key, now, player.id)
    .run();
  await dropCachedNames(now);
  return json(200, { nickname: name });
}

async function submit(request, env, now, fetchFn) {
  const body = await readBody(request);
  const db = env.DB;
  const player = await authenticate(db, body);
  await noteApp(db, request, player.id);

  const day = body.day;
  if (!acceptsDay(day, now)) throw new HttpError(422, 'day_closed');
  const device = player.device_hash ?? (await deviceHash(env, body.device));

  const answers = body.answers;
  if (!Array.isArray(answers) || answers.length !== QUESTIONS_PER_DAY) {
    throw new HttpError(400, 'bad_answers');
  }
  const content = await loadContent(
    env.CONTENT_BASE ?? DEFAULTS.CONTENT_BASE,
    fetchFn,
    now,
  );
  const ids = answers.map((a) => a?.q);
  if (!isDailySet(content.days, day, ids)) {
    throw new HttpError(422, 'wrong_questions');
  }

  let points = 0;
  let hits = 0;
  let hitMask = 0;
  for (const [k, a] of answers.entries()) {
    const q = content.questions.get(a.q);
    if (!q) throw new HttpError(422, 'wrong_questions');
    const empty = a.low === null && a.high === null;
    if (
      !empty &&
      !(validBound(q.kind, a.low) && validBound(q.kind, a.high) && a.low <= a.high)
    ) {
      throw new HttpError(400, 'bad_answers');
    }
    const low = empty ? null : a.low;
    const high = empty ? null : a.high;
    points += scoreFor(q.kind, low, high, q.answer, scaleOn(content, q, day));
    if (isHit(low, high, q.answer)) {
      hits++;
      hitMask |= 1 << k;
    }
  }

  // The first submission of a day counts; a retry gets the same answer.
  const sent = await myScore(db, day, player.id);
  if (!sent && device) {
    // Another account on this device already sent this day.
    const played = await db
      .prepare('SELECT 1 AS x FROM device_days WHERE device_hash = ? AND day = ?')
      .bind(device, day)
      .first();
    if (played) throw new HttpError(422, 'already_played');
    if (!player.device_hash) await claimDevice(db, player.id, device);
  }
  await db.batch([
    db
      .prepare(
        'INSERT OR IGNORE INTO scores (day, player_id, points, hits, submitted_at, suspect, look, hit_mask) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      )
      .bind(
        day,
        player.id,
        points,
        hits,
        now,
        points >= setting(env, 'SUSPECT_POINTS') ? 1 : 0,
        cleanLook(body.look),
        hitMask,
      ),
    ...(device
      ? [
          db
            .prepare(
              'INSERT OR IGNORE INTO device_days (device_hash, day) VALUES (?, ?)',
            )
            .bind(device, day),
        ]
      : []),
  ]);
  if (!sent) await dropCachedBoard(day);
  const mine = await myScore(db, day, player.id);
  return json(200, {
    day,
    points: mine.points,
    hits: mine.hits,
    rank: mine.rank,
    players: await dayPlayers(db, day, player.id),
  });
}

/** Players on [day]'s board: hidden ones count only for themselves. */
async function dayPlayers(db, day, viewerId = null) {
  const row = await db
    .prepare(
      `SELECT COUNT(*) AS n FROM scores s JOIN players p ON p.id = s.player_id
        WHERE s.day = ? AND (p.hidden = 0 OR p.id = ?)`,
    )
    .bind(day, viewerId)
    .first();
  return row.n;
}

/**
 * The player's score and rank on [day], or null. Ties go to whoever sent
 * first, so ranks are unique.
 */
async function myScore(db, day, playerId) {
  const row = await db
    .prepare(
      'SELECT points, hits, submitted_at FROM scores WHERE day = ? AND player_id = ?',
    )
    .bind(day, playerId)
    .first();
  if (!row) return null;
  const ahead = await db
    .prepare(
      `SELECT COUNT(*) AS n FROM scores s JOIN players p ON p.id = s.player_id
        WHERE s.day = ?1 AND p.hidden = 0 AND (
         s.points > ?2
         OR (s.points = ?2 AND s.submitted_at < ?3)
         OR (s.points = ?2 AND s.submitted_at = ?3 AND s.player_id < ?4))`,
    )
    .bind(day, row.points, row.submitted_at, playerId)
    .first();
  return { rank: ahead.n + 1, points: row.points, hits: row.hits };
}

/** The edge cache of the boards; absent outside Workers (tests). */
function boardCache() {
  return globalThis.caches?.default ?? null;
}

function boardCacheKey(day) {
  return new Request(`https://board.cache/v1/day/${day}`);
}

function archiveCacheKey(today) {
  return new Request(`https://board.cache/v1/archive/${today}`);
}

/**
 * A player's name or mascot changed, or they left: the next read of the
 * archive and the open days' boards is fresh, so they see it at once.
 */
async function dropCachedNames(now) {
  const cache = boardCache();
  if (!cache) return;
  const today = turkeyDayIndex(now);
  await Promise.all(
    [
      archiveCacheKey(today),
      ...[today - 1, today, today + 1].map(boardCacheKey),
    ].map((key) => cache.delete(key)),
  );
}

function communityCacheKey(day) {
  return new Request(`https://board.cache/v1/day/${day}/stats`);
}

/** A new score changes [day]'s board: the next read rebuilds it. */
async function dropCachedBoard(day) {
  const cache = boardCache();
  await Promise.all([
    cache?.delete(boardCacheKey(day)),
    cache?.delete(communityCacheKey(day)),
  ]);
}

/**
 * The top of [day]'s board as everyone sees it, or as [viewerId] sees it
 * when that player is hidden: a hidden player still finds themselves on
 * it, nobody else does.
 */
async function topOfBoard(env, day, viewerId) {
  const db = env.DB;
  // Duel bots (bot.js) have players rows but never play the daily set.
  const total = await db
    .prepare('SELECT COUNT(*) AS n FROM players WHERE id NOT IN (SELECT id FROM bots)')
    .first();
  const limit =
    total.n >= setting(env, 'FULL_BOARD_AT')
      ? setting(env, 'FULL_BOARD')
      : setting(env, 'SMALL_BOARD');
  const { results } = await db
    .prepare(
      `SELECT s.player_id, p.nickname, s.points, s.hits
         FROM scores s JOIN players p ON p.id = s.player_id
        WHERE s.day = ? AND (p.hidden = 0 OR p.id = ?)
        ORDER BY s.points DESC, s.submitted_at ASC, s.player_id ASC
        LIMIT ?`,
    )
    .bind(day, viewerId, limit)
    .all();
  return {
    players: await dayPlayers(db, day, viewerId),
    limit,
    top: results.map((r, i) => ({
      rank: i + 1,
      id: r.player_id,
      nickname: r.nickname,
      points: r.points,
      hits: r.hits,
    })),
  };
}

/** The shared top, from the edge cache for up to BOARD_CACHE_SECONDS. */
async function cachedTop(env, day) {
  const cache = boardCache();
  const key = boardCacheKey(day);
  const hit = await cache?.match(key);
  if (hit) return hit.json();
  const top = await topOfBoard(env, day, null);
  await cache?.put(
    key,
    json(200, top, `public, max-age=${setting(env, 'BOARD_CACHE_SECONDS')}`),
  );
  return top;
}

async function board(day, url, env, now) {
  if (!readableDay(day, now)) throw new HttpError(404, 'not_found');
  const db = env.DB;
  const playerId = url.searchParams.get('player');
  const viewer = playerId
    ? await db
        .prepare('SELECT hidden FROM players WHERE id = ?')
        .bind(playerId)
        .first()
    : null;
  const shared = viewer?.hidden
    ? await topOfBoard(env, day, playerId)
    : await cachedTop(env, day);
  // A hidden player is ranked among the visible ones, as if on the board.
  const me = playerId ? await myScore(db, day, playerId) : null;
  return json(
    200,
    {
      day,
      players: shared.players,
      limit: shared.limit,
      top: shared.top.map(({ id, ...row }) => ({
        ...row,
        me: id === playerId,
      })),
      me,
    },
    'no-store',
  );
}

/**
 * How everyone did on [day], without names. The app works out "better than
 * %62" itself from the points, so a player who never joined sends nothing.
 * Hidden players are left out. Under COMMUNITY_MIN players only their
 * number is given; `questions` is null while too few scores carry a
 * hit_mask.
 */
async function community(day, env, now) {
  if (!readableDay(day, now)) throw new HttpError(404, 'not_found');
  const cache = boardCache();
  const hit = await cache?.match(communityCacheKey(day));
  if (hit) return json(200, await hit.json());
  const from = `FROM scores s JOIN players p ON p.id = s.player_id
                WHERE s.day = ? AND p.hidden = 0`;
  const { results } = await env.DB.prepare(
    `SELECT s.points AS points, COUNT(*) AS n ${from} GROUP BY s.points ORDER BY s.points`,
  )
    .bind(day)
    .all();
  const players = results.reduce((sum, r) => sum + r.n, 0);
  const min = setting(env, 'COMMUNITY_MIN');
  const body = { day, players, scores: null, questions: null };
  if (players >= min) {
    body.scores = results.map((r) => [r.points, r.n]);
    const bits = Array.from(
      { length: QUESTIONS_PER_DAY },
      (_, k) => `SUM((s.hit_mask >> ${k}) & 1) AS q${k}`,
    );
    const row = await env.DB.prepare(
      `SELECT COUNT(*) AS n, ${bits.join(', ')} ${from} AND s.hit_mask IS NOT NULL`,
    )
      .bind(day)
      .first();
    if (row.n >= min) {
      body.questions = bits.map((_, k) => Math.round((row[`q${k}`] / row.n) * 100));
    }
  }
  await cache?.put(
    communityCacheKey(day),
    json(200, body, `public, max-age=${setting(env, 'BOARD_CACHE_SECONDS')}`),
  );
  return json(200, body);
}

/** Everything of [player] {id, nickname} goes; their backup stays theirs. */
function removal(db, player) {
  return [
    db.prepare('DELETE FROM scores WHERE player_id = ?').bind(player.id),
    db.prepare('DELETE FROM duel_ratings WHERE player_id = ?').bind(player.id),
    db.prepare('DELETE FROM year_awards WHERE player_id = ?').bind(player.id),
    db.prepare('DELETE FROM profiles WHERE player_id = ?').bind(player.id),
    db.prepare('UPDATE backups SET player_id = NULL WHERE player_id = ?').bind(player.id),
    db.prepare('DELETE FROM players WHERE id = ?').bind(player.id),
    db
      .prepare("DELETE FROM mod_log WHERE kind = 'name' AND target = ?")
      .bind(nicknameKey(player.nickname)),
  ];
}

async function remove(request, env, now) {
  const body = await readBody(request);
  const player = await authenticate(env.DB, body);
  await env.DB.batch(removal(env.DB, player));
  await dropCachedNames(now);
  await countUse(env.DB, request, 'leave', now);
  return json(200, { deleted: true });
}

/** Opens a tournament room for its host and returns the code. */
async function createTournament(request, env, now) {
  if (!env.TOURNAMENT_ROOMS) throw new HttpError(404, 'not_found');
  await limitDuel(request, env);
  const code = await openRoom(env, undefined, env.TOURNAMENT_ROOMS);
  if (!code) throw new HttpError(503, 'busy');
  await countUse(env.DB, request, 'tournament', now);
  return json(201, { code });
}

async function connectTournament(request, env, code) {
  const room = normalizeRoomCode(code);
  if (!room) throw new HttpError(404, 'no_room');
  if (!env.TOURNAMENT_ROOMS) throw new HttpError(404, 'not_found');
  if (request.headers.get('upgrade') !== 'websocket') {
    throw new HttpError(426, 'websocket_only');
  }
  await limitDuel(request, env);
  const banned = await refuseBanned(request, env);
  if (banned) return banned;
  return roomStub(env, room, env.TOURNAMENT_ROOMS).fetch(request);
}

/** How long the connection test's WebSocket stays open at most. */
export const ECHO_MS = 30_000;

/** What the echo socket answers to [data]: the app's ping gets a pong. */
export function echoReply(data) {
  return data === '{"t":"ping"}' ? '{"t":"pong"}' : null;
}

/**
 * A WebSocket that answers pings, for the app's connection test (Ayarlar →
 * Bağlantı testi): shows whether a network lets WebSockets through and
 * keeps them alive. No Durable Object, nothing stored; closes after ECHO_MS.
 */
async function echo(request, env) {
  if (request.headers.get('upgrade') !== 'websocket') {
    throw new HttpError(426, 'websocket_only');
  }
  await limitDuel(request, env);
  const [client, server] = Object.values(new WebSocketPair());
  server.accept();
  const timer = setTimeout(() => server.close(1000, 'done'), ECHO_MS);
  server.addEventListener('message', (event) => {
    const reply = echoReply(event.data);
    if (reply) server.send(reply);
  });
  server.addEventListener('close', () => clearTimeout(timer));
  return new Response(null, { status: 101, webSocket: client });
}

async function createRoom(request, env, now) {
  if (!env.DUEL_ROOMS) throw new HttpError(404, 'not_found');
  await limitDuel(request, env);
  const mode = new URL(request.url).searchParams.get('mode');
  const code = await openRoom(env, undefined, undefined, mode ?? 'bank');
  if (!code) throw new HttpError(503, 'busy');
  await countUse(env.DB, request, mode === 'math' ? 'friend_math' : 'friend', now);
  return json(201, { code });
}

async function connectRoom(request, env, code) {
  const room = normalizeRoomCode(code);
  if (!room) throw new HttpError(404, 'no_room');
  requireWebSocket(request, env);
  await limitDuel(request, env);
  const banned = await refuseBanned(request, env);
  if (banned) return banned;
  return roomStub(env, room).fetch(request);
}

function requireWebSocket(request, env) {
  if (!env.DUEL_ROOMS) throw new HttpError(404, 'not_found');
  if (request.headers.get('upgrade') !== 'websocket') {
    throw new HttpError(426, 'websocket_only');
  }
}

/**
 * The archive (archive.js): it changes when a day or a month ends, so it
 * is kept in the edge cache for ARCHIVE_CACHE_SECONDS under today's key.
 */
async function archiveOf(env, now) {
  const today = turkeyDayIndex(now);
  const cache = boardCache();
  const key = archiveCacheKey(today);
  const hit = await cache?.match(key);
  if (hit) return hit;
  const body = await archive(env.DB, today, ranked.monthOf(now));
  const reply = json(200, body, `public, max-age=${ARCHIVE_CACHE_SECONDS}`);
  await cache?.put(key, reply.clone());
  return reply;
}

/**
 * The monthly ranked duel table (ranked.js): ?mode=bank|math, ?month=YYYYMM
 * (this month or the one before; default this one), ?player=ID for the
 * viewer's own line.
 */
async function rankedTable(url, env, now) {
  const params = url.searchParams;
  const mode = params.get('mode') === 'math' ? 'math' : 'bank';
  const current = ranked.monthOf(now);
  const month = params.has('month')
    ? ranked.parseMonth(params.get('month'))
    : current;
  if (month !== current && month !== ranked.previousMonth(current)) {
    throw new HttpError(404, 'no_month');
  }
  const limit = Number(setting(env, 'FULL_BOARD'));
  const viewer = params.get('player');
  const body = await ranked.table(
    env.DB,
    month,
    mode,
    viewer && viewer.length <= 64 ? viewer : null,
    limit,
  );
  return json(200, { ...body, current });
}

/** The winners of a year (awards.js): ?year=YYYY, by default the latest. */
async function yearAwards(url, env) {
  const raw = url.searchParams.get('year');
  if (raw !== null && !/^\d{4}$/.test(raw)) throw new HttpError(400, 'bad_year');
  const viewer = url.searchParams.get('player');
  return json(
    200,
    await awards(
      env.DB,
      raw === null ? null : Number(raw),
      viewer && viewer.length <= 64 ? viewer : null,
    ),
  );
}

/** How many days a player finished first (awards.js): ?player={id}. */
async function dayFirsts(url, env, now) {
  const player = url.searchParams.get('player');
  if (!player || player.length > 64) throw new HttpError(400, 'bad_player');
  return json(200, { firsts: await firstsOf(env.DB, player, now) });
}

async function readProfile(request, url, env, now) {
  await limit(request, env, 'profile');
  const name = cleanNickname(url.searchParams.get('name') ?? '');
  const profile = name && (await profileOf(env.DB, nicknameKey(name), now));
  if (!profile) throw new HttpError(404, 'no_player');
  return json(200, profile);
}

async function writeProfile(request, env, now) {
  const body = await readBody(request);
  const player = await authenticate(env.DB, body);
  const saved = await saveProfile(env.DB, player.id, body, now);
  if (!saved) throw new HttpError(400, 'bad_profile');
  await dropCachedNames(now);
  return json(200, saved);
}

/** Random opponent: one lobby pairs up whoever is waiting. */
async function findOpponent(request, env, now) {
  requireWebSocket(request, env);
  await limitDuel(request, env);
  const banned = await refuseBanned(request, env);
  if (banned) return banned;
  // Math duels wait in a lobby of their own.
  const mode = new URL(request.url).searchParams.get('mode');
  const name = mode === 'math' ? 'lobby-math' : 'lobby';
  await countUse(env.DB, request, mode === 'math' ? 'random_math' : 'random', now);
  return env.DUEL_LOBBY.get(env.DUEL_LOBBY.idFromName(name)).fetch(request);
}

/**
 * /v1/backup/…: the player's progress, kept and moved (backup.js). [action]
 * is the last part of the path.
 */
async function backups(request, env, action, now) {
  await limit(request, env, `backup-${action}`);
  const body = await readBody(request, backup.MAX_SAVE_BYTES);
  const db = env.DB;
  const device = await deviceHash(env, body.device);
  const context = { device, player: null, ownBackup: body.own, remove: removal };
  if (body.player) {
    // An account that is gone is no reason to lose the progress too.
    context.player = await authenticate(db, body.player).catch((e) => {
      if (e instanceof HttpError) return null;
      throw e;
    });
  }
  switch (action) {
    case 'save': {
      const ip = request.headers.get('cf-connecting-ip') ?? 'unknown';
      context.ipHash = await sha256(`${env.IP_SALT ?? 'kabaca'}:${ip}`);
      return json(200, await backup.save(db, body, context, now));
    }
    case 'status':
      return json(200, await backup.status(db, body, context, now));
    case 'peek':
      return json(200, await backup.peek(db, body, context, now));
    case 'claim':
    case 'undo': {
      const result = await backup[action](db, body, context, now);
      await dropCachedNames(now);
      return json(200, result);
    }
    case 'account': {
      // A copied account without a backup: only the account moves.
      if (!context.player) throw new HttpError(401, 'unauthorized');
      const account = await backup.moveAccount(db, context.player.id, context, now);
      await dropCachedNames(now);
      return json(200, { account });
    }
    case 'delete':
      return json(200, await backup.erase(db, body, now));
  }
  throw new HttpError(404, 'not_found');
}

async function deviceStatus(request, env, now) {
  const body = await readBody(request);
  const device = await deviceHash(env, body.device);
  if (!device) throw new HttpError(400, 'bad_device');
  const db = env.DB;
  const owner = await db
    .prepare('SELECT id, nickname FROM players WHERE device_hash = ?')
    .bind(device)
    .first();
  let account = null;
  if (owner) {
    const token = randomToken();
    await db
      .prepare('UPDATE players SET token_hash = ? WHERE id = ?')
      .bind(await sha256(token), owner.id)
      .run();
    await noteApp(db, request, owner.id);
    account = { id: owner.id, token, nickname: owner.nickname };
  }
  const { results } = await db
    .prepare(
      'SELECT day FROM device_days WHERE device_hash = ? AND day >= ? ORDER BY day',
    )
    .bind(device, turkeyDayIndex(now) - 1)
    .all();
  return json(200, { account, days: results.map((r) => r.day) });
}

/** The moderation panel's page (public/admin.html) on the API host. */
async function adminPage(request, env) {
  if (!admin.adminEnabled(env) || !env.ASSETS) throw new HttpError(404, 'not_found');
  const url = new URL(request.url);
  url.pathname = '/admin.html';
  const response = await env.ASSETS.fetch(new Request(url));
  if (response.status !== 200) return response;
  const headers = new Headers(response.headers);
  headers.set('cache-control', 'no-store');
  headers.set('x-content-type-options', 'nosniff');
  headers.set('x-frame-options', 'DENY');
  headers.set('referrer-policy', 'no-referrer');
  headers.set('x-robots-tag', 'noindex, nofollow');
  headers.set(
    'content-security-policy',
    "default-src 'none'; script-src 'self' 'unsafe-inline'; style-src 'unsafe-inline'; " +
      "connect-src 'self'; img-src 'self' data:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
  );
  return new Response(response.body, { status: 200, headers });
}

/**
 * /v1/admin/…: the panel's API, also used by Claude's fortnightly check
 * with its own key and fewer rights. A wrong token is limited per IP.
 */
async function adminApi(request, env, path, url, now, fetchFn) {
  if (!admin.adminEnabled(env)) throw new HttpError(404, 'not_found');
  const actor = await admin.actorOf(request, env, now);
  if (!actor) {
    await limitDuel(request, env);
    throw new HttpError(401, 'unauthorized');
  }
  const db = env.DB;
  const q = (name) => url.searchParams.get(name);
  const content = () =>
    loadContent(env.CONTENT_BASE ?? DEFAULTS.CONTENT_BASE, fetchFn, now);
  const places = () =>
    admin.loadPlaces(env.CONTENT_BASE ?? DEFAULTS.CONTENT_BASE, fetchFn);
  const platform = q('platform');
  try {
    if (request.method === 'GET') {
      switch (path) {
        case '/v1/admin/overview':
          return json(
            200,
            await overview(db, await content(), { range: Number(q('range') ?? 30), platform }, now),
          );
        case '/v1/admin/counts':
          return json(200, await admin.counts(db, now));
        case '/v1/admin/reports':
          return json(200, { reports: await admin.reports(db, platform) });
        case '/v1/admin/suspects':
          return json(200, {
            suspects: await admin.suspects(db, Number(q('days') ?? 3), now, platform),
          });
        case '/v1/admin/players':
          return json(200, await admin.players(db, Object.fromEntries(url.searchParams)));
        case '/v1/admin/player':
          return json(200, await admin.playerDetail(db, q('name'), await content(), now));
        case '/v1/admin/questions':
          return json(200, {
            questions: await admin.questionReports(db, await content(), places, platform),
          });
        case '/v1/admin/question':
          return json(200, await admin.questionDetail(db, await content(), places, q('id'), now));
        case '/v1/admin/question-search':
          return json(200, admin.searchQuestions(await content(), q('q')));
        case '/v1/admin/banned':
          return json(200, { banned: await admin.banned(db) });
        case '/v1/admin/log':
          return json(200, await admin.log(db, q('before')));
        case '/v1/admin/bridge':
          return json(200, await admin.bridgeState(db));
        case '/v1/admin/inbox':
          return json(200, await admin.inbox(db, await content(), places, now));
      }
    } else if (request.method === 'POST' && path === '/v1/admin/action') {
      const body = await readBody(request);
      return json(200, await admin.perform(db, body, { actor, now, content }));
    }
  } catch (e) {
    if (e instanceof admin.AdminError) throw new HttpError(e.status, e.code);
    throw e;
  }
  throw new HttpError(404, 'not_found');
}

/**
 * GET /v1/reward: AdMob's server-side verification callback for a watched
 * rewarded ad (src/reward.js). "rename" lifts the player's rename wait.
 * Answers 200 to any genuine callback, so AdMob does not retry it.
 */
async function reward(url, env, now, fetchFn) {
  const params = await verifyCallback(url.search.slice(1), fetchFn, now);
  if (!params) throw new HttpError(403, 'bad_signature');
  const at = Number(params.get('timestamp'));
  if (!Number.isFinite(at) || Math.abs(now - at) > REWARD_MAX_AGE_MS) {
    throw new HttpError(403, 'stale');
  }
  const player = params.get('user_id');
  if (params.get('custom_data') === 'rename' && player) {
    await env.DB.prepare('UPDATE players SET renamed_at = NULL WHERE id = ?')
      .bind(player)
      .run();
  }
  return json(200, { ok: true });
}

/** Routes one request. [now] and [fetchFn] are replaceable in tests. */
export async function handle(request, env, now = Date.now(), fetchFn = fetch) {
  const url = new URL(request.url);
  if (LANDING_HOSTS.has(url.hostname)) return landing(request, env);
  const path = url.pathname.replace(/\/+$/, '');
  try {
    if (path.startsWith('/v1/admin/')) {
      return await adminApi(request, env, path, url, now, fetchFn);
    }
    if (request.method === 'GET') {
      if (path === '/admin') return await adminPage(request, env);
      const match = /^\/v1\/day\/(-?\d+)$/.exec(path);
      if (match) return await board(Number(match[1]), url, env, now);
      const stats = /^\/v1\/day\/(-?\d+)\/stats$/.exec(path);
      if (stats) return await community(Number(stats[1]), env, now);
      const room = /^\/v1\/duel\/rooms\/([^/]+)$/.exec(path);
      if (room) return await connectRoom(request, env, room[1]);
      if (path === '/v1/duel/random') return await findOpponent(request, env, now);
      if (path === '/v1/duel/ranked') return await rankedTable(url, env, now);
      if (path === '/v1/archive') return await archiveOf(env, now);
      if (path === '/v1/awards') return await yearAwards(url, env);
      if (path === '/v1/profile') return await readProfile(request, url, env, now);
      if (path === '/v1/firsts') return await dayFirsts(url, env, now);
      const cup = /^\/v1\/tournament\/rooms\/([^/]+)$/.exec(path);
      if (cup) return await connectTournament(request, env, cup[1]);
      if (path === '' || path === '/v1') return json(200, { ok: true });
      if (path === '/v1/echo') return await echo(request, env);
      if (path === '/v1/reward') return await reward(url, env, now, fetchFn);
      throw new HttpError(404, 'not_found');
    }
    if (request.method === 'POST') {
      if (path.startsWith('/v1/backup/')) {
        return await backups(request, env, path.slice('/v1/backup/'.length), now);
      }
      switch (path) {
        case '/v1/register':
          return await register(request, env, now);
        case '/v1/rename':
          return await rename(request, env, now);
        case '/v1/submit':
          return await submit(request, env, now, fetchFn);
        case '/v1/profile':
          return await writeProfile(request, env, now);
        case '/v1/delete':
          return await remove(request, env, now);
        case '/v1/device':
          return await deviceStatus(request, env, now);
        case '/v1/duel/rooms':
          return await createRoom(request, env, now);
        case '/v1/tournament/rooms':
          return await createTournament(request, env, now);
        case '/v1/report':
          return await report(request, env, now);
        case '/v1/question-report':
          return await reportQuestion(request, env, now);
      }
      throw new HttpError(404, 'not_found');
    }
    throw new HttpError(405, 'method_not_allowed');
  } catch (e) {
    if (e instanceof HttpError) {
      return json(e.status, { error: e.code, ...e.extra });
    }
    console.error(e);
    return json(500, { error: 'server_error' });
  }
}

/** Daily clean-up: hashed IPs of the rate limit are kept one day at most. */
export async function cleanUp(env, now = Date.now()) {
  await env.DB.prepare('DELETE FROM register_log WHERE at < ?')
    .bind(now - 24 * HOUR_MS)
    .run();
  await env.DB.prepare('DELETE FROM reports WHERE at < ?')
    .bind(now - REPORT_KEEP_DAYS * 24 * HOUR_MS)
    .run();
  await env.DB.prepare('DELETE FROM mod_log WHERE at < ?')
    .bind(now - LOG_DAYS * 24 * HOUR_MS)
    .run();
  await env.DB.prepare('DELETE FROM question_reports WHERE at < ?')
    .bind(now - QUESTION_REPORT_DAYS * 24 * HOUR_MS)
    .run();
  await backup.cleanUp(env.DB, now);
  // First: a year that cannot be settled keeps its duels until it is.
  await settle(env.DB, now);
  await ranked.cleanUp(env.DB, now);
  // Scores are accepted up to yesterday: older device days are not needed.
  await env.DB.prepare('DELETE FROM device_days WHERE day < ?')
    .bind(turkeyDayIndex(now) - 2)
    .run();
}

/**
 * Ties an account from an app older than 1.0.3 to its device, unless the
 * device already belongs to another account.
 */
async function claimDevice(db, playerId, device) {
  await db
    .prepare(
      `UPDATE players SET device_hash = ?1 WHERE id = ?2 AND device_hash IS NULL
         AND NOT EXISTS (SELECT 1 FROM players WHERE device_hash = ?1)`,
    )
    .bind(device, playerId)
    .run();
}

export default {
  fetch: (request, env) => handle(request, env),
  scheduled: (_event, env, ctx) => ctx.waitUntil(cleanUp(env)),
};
