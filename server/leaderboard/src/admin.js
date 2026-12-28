// The moderation panel's API (public/admin.html, served at /admin on the
// API host).
//
// Every request carries `Authorization: Bearer <token>`. Two tokens work:
//
//   ADMIN_TOKEN, a Worker secret (`npx wrangler secret put ADMIN_TOKEN`, 32+
//   random characters): the moderator, everything. Without the secret the
//   panel and its API do not exist (404).
//   The bridge key, made and withdrawn in the panel (table bridge_key, only
//   its SHA-256 is kept): Claude's fortnightly check (tools/bridge.py). It
//   reads everything but may only do BRIDGE_ACTIONS, each with a note, at
//   most BRIDGE_DAILY a day. It cannot delete anyone or make keys.
//
// Wrong tokens count against the per-IP limit (DUEL_LIMITER).
//
//   GET  /v1/admin/overview?range=30&platform=ios   statistics (admin_stats.js)
//   GET  /v1/admin/counts                  what waits for a look
//   GET  /v1/admin/reports?platform=       names reported in the last 30 days,
//                                          with every single report
//   GET  /v1/admin/suspects?days=3         suspect scores of the last days
//   GET  /v1/admin/players?q=&platform=&status=&sort=&dir=&offset=&limit=
//   GET  /v1/admin/player?name=AD          everything about one player
//   GET  /v1/admin/banned                  banned names
//   GET  /v1/admin/questions?platform=     questions reported in the last 30 days
//   GET  /v1/admin/question?id=            one question, its days and reports
//   GET  /v1/admin/question-search?q=      questions of the bank by text or id
//   GET  /v1/admin/log?before=ID           what was done, newest first
//   GET  /v1/admin/bridge                  the bridge key's state
//   GET  /v1/admin/inbox                   all open work in one reply, for the check
//   POST /v1/admin/action {action, …}      see perform()
//
// platform is the player's app on player and score lists, and the reporting
// app's on report lists: ios, android or unknown.

import { turkeyDayIndex, QUESTIONS_PER_DAY } from './days.js';
import { mathAnswer, parseMathId } from './math.js';
import { cleanNickname, nicknameKey } from './nickname.js';
import { onPlatform } from './platform.js';

const NAME_ACTIONS = new Set([
  'hide', 'unhide', 'ban', 'unban', 'dismiss',
  'reset_name', 'clear_wait', 'delete_score', 'clear_suspect', 'delete_player',
]);
const BRIDGE_ACTIONS = new Set([
  'hide', 'unhide', 'ban', 'unban', 'dismiss', 'dismiss_question', 'close_fix',
]);
const BRIDGE_DAILY = 60;
const MIN_TOKEN_LENGTH = 24;
const DAY_MS = 24 * 60 * 60 * 1000;
/** Characters of a reporter's hash the panel gets: enough to tell apart. */
const REPORTER_CODE = 12;

export class AdminError extends Error {
  constructor(status, code) {
    super(code);
    this.status = status;
    this.code = code;
  }
}

async function digest(text) {
  return new Uint8Array(
    await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text)),
  );
}

/** Whether the panel is switched on: a long enough ADMIN_TOKEN secret. */
export function adminEnabled(env) {
  return typeof env.ADMIN_TOKEN === 'string' && env.ADMIN_TOKEN.length >= MIN_TOKEN_LENGTH;
}

const hex = (bytes) => [...bytes].map((b) => b.toString(16).padStart(2, '0')).join('');

/** Compares in constant time, so the timing tells nothing about the token. */
function same(a, b) {
  let diff = a.length ^ b.length;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i % b.length);
  return diff === 0;
}

/** Who sends [request]: 'panel' (the moderator), 'claude' (the bridge) or null. */
export async function actorOf(request, env, now) {
  const match = /^Bearer (.+)$/.exec(request.headers.get('authorization') ?? '');
  if (!adminEnabled(env) || !match) return null;
  const sent = hex(await digest(match[1]));
  if (same(sent, hex(await digest(env.ADMIN_TOKEN)))) return 'panel';
  const key = await env.DB.prepare('SELECT hash, used_at FROM bridge_key WHERE id = 1').first();
  if (!key || !same(sent, key.hash)) return null;
  if (now - (key.used_at ?? 0) > 60_000) {
    await env.DB.prepare('UPDATE bridge_key SET used_at = ? WHERE id = 1').bind(now).run();
  }
  return 'claude';
}

function keyOf(raw) {
  const name = typeof raw === 'string' ? cleanNickname(raw) : null;
  if (!name) throw new AdminError(400, 'bad_name');
  return { name, key: nicknameKey(name) };
}

// --- Names ---

/** When the moderator last decided on each target of [kind], by target. */
async function decisions(db, kind) {
  const { results } = await db
    .prepare('SELECT target, MAX(at) AS at FROM mod_log WHERE kind = ? GROUP BY target')
    .bind(kind)
    .all();
  return new Map(results.map((r) => [r.target, r.at]));
}

/** How many reports of any kind each reporter sent, by full hash. */
async function reporterTotals(db) {
  const { results } = await db
    .prepare(
      `SELECT reporter, COUNT(*) AS n,
              EXISTS (SELECT 1 FROM muted_reporters m WHERE m.reporter = u.reporter) AS muted
         FROM (SELECT reporter FROM reports UNION ALL SELECT reporter FROM question_reports) u
        GROUP BY reporter`,
    )
    .all();
  return new Map(results.map((r) => [r.reporter, r]));
}

function reportItem(row, totals) {
  const total = totals.get(row.reporter);
  return {
    at: row.at,
    platform: row.platform ?? null,
    build: row.app_build ?? null,
    reporter: row.reporter.slice(0, REPORTER_CODE),
    reporterTotal: total?.n ?? 1,
    muted: total?.muted === 1,
  };
}

const newestFirst = (a, b) => b.last - a.last;
const openFirst = (a, b) => Number(b.open) - Number(a.open) || b.reports - a.reports || newestFirst(a, b);

/** Reported names, those without a decision since the last report first. */
export async function reports(db, platform) {
  const [{ results }, totals, decided] = await Promise.all([
    db
      .prepare(
        `SELECT r.*, p.nickname AS player, p.created_at, p.platform AS player_platform,
                COALESCE(p.hidden, 0) AS hidden,
                EXISTS (SELECT 1 FROM bots b WHERE b.id = p.id) AS bot,
                (SELECT COUNT(*) FROM scores s WHERE s.player_id = p.id) AS days,
                EXISTS (SELECT 1 FROM banned_names b WHERE b.name_key = r.name_key) AS banned
           FROM reports r LEFT JOIN players p ON p.nickname_key = r.name_key
          WHERE 1 = 1${onPlatform(platform, 'r')}
          ORDER BY r.at DESC LIMIT 2000`,
      )
      .all(),
    reporterTotals(db),
    decisions(db, 'name'),
  ]);
  const byKey = new Map();
  for (const r of results) {
    const row = byKey.get(r.name_key) ?? {
      name: r.player ?? r.nickname,
      reports: 0,
      places: [],
      last: r.at,
      player: r.player !== null,
      playerPlatform: r.player_platform ?? null,
      joined: r.created_at ?? null,
      days: r.days,
      bot: r.bot === 1,
      hidden: r.hidden === 1,
      banned: r.banned === 1,
      open: (decided.get(r.name_key) ?? 0) < r.at,
      items: [],
    };
    row.reports++;
    if (!row.places.includes(r.place)) row.places.push(r.place);
    row.items.push({ ...reportItem(r, totals), place: r.place });
    byKey.set(r.name_key, row);
  }
  return [...byKey.values()].sort(openFirst).slice(0, 200);
}

export async function suspects(db, days, now, platform) {
  const span = Math.min(400, Math.max(1, Number.isFinite(days) ? days : 3));
  const from = turkeyDayIndex(now) - (span - 1);
  const { results } = await db
    .prepare(
      `SELECT s.day, p.nickname, s.points, s.hits, p.hidden, p.platform, s.submitted_at,
              (SELECT ROUND(AVG(o.points)) FROM scores o
                WHERE o.player_id = p.id AND o.day != s.day) AS usual,
              (SELECT COUNT(*) FROM scores o WHERE o.player_id = p.id) AS days
         FROM scores s JOIN players p ON p.id = s.player_id
        WHERE s.suspect = 1 AND s.day >= ?${onPlatform(platform, 'p')}
        ORDER BY s.day DESC, s.points DESC LIMIT 200`,
    )
    .bind(from)
    .all();
  return results.map((r) => ({
    day: r.day,
    name: r.nickname,
    points: r.points,
    hits: r.hits,
    hidden: r.hidden === 1,
    platform: r.platform ?? null,
    at: r.submitted_at,
    usual: r.usual,
    days: r.days,
  }));
}

const NOT_BOT = 'p.id NOT IN (SELECT id FROM bots)';
const BANNED = 'EXISTS (SELECT 1 FROM banned_names b WHERE b.name_key = p.nickname_key)';
const STATUS = {
  all: NOT_BOT,
  visible: `${NOT_BOT} AND p.hidden = 0 AND NOT ${BANNED}`,
  hidden: `${NOT_BOT} AND p.hidden = 1`,
  banned: BANNED,
  reported: 'EXISTS (SELECT 1 FROM reports r WHERE r.name_key = p.nickname_key)',
  suspect: 'EXISTS (SELECT 1 FROM scores s WHERE s.player_id = p.id AND s.suspect = 1)',
  never: `${NOT_BOT} AND NOT EXISTS (SELECT 1 FROM scores s WHERE s.player_id = p.id)`,
  bots: 'p.id IN (SELECT id FROM bots)',
};
const SORTS = {
  name: 'nickname_key',
  joined: 'created_at',
  last: 'last',
  days: 'days',
  average: 'average',
  best: 'best',
  duels: 'duels',
};

const pick = (table, key, fallback) =>
  table[Object.hasOwn(table, String(key)) ? key : fallback];

/** One page of the players, filtered and sorted, and how many there are. */
export async function players(db, params) {
  const { q, platform, status, sort, dir } = params;
  // The start of a name, folded the way names are kept unique, so "şey"
  // finds "Şeyma"; elsewhere in the name too, after those.
  const text = typeof q === 'string' ? nicknameKey(q.normalize('NFC').trim()).slice(0, 16) : '';
  const limit = Math.min(200, Math.max(1, Math.trunc(Number(params.limit)) || 50));
  const offset = Math.max(0, Math.trunc(Number(params.offset)) || 0);
  const where =
    `${pick(STATUS, status, 'all')}${onPlatform(platform, 'p')}` +
    (text ? ' AND instr(p.nickname_key, ?1) > 0' : ' AND ?1 = ?1');
  const order = pick(SORTS, sort, 'last');
  const down = dir === 'asc' ? 'ASC' : 'DESC';
  const [{ results }, count] = await Promise.all([
    db
      .prepare(
        `SELECT * FROM (
           SELECT p.id, p.nickname, p.nickname_key, p.hidden, p.created_at, p.platform, p.app_build,
                  p.id IN (SELECT id FROM bots) AS bot, ${BANNED} AS banned,
                  COUNT(s.day) AS days, ROUND(AVG(s.points)) AS average, MAX(s.points) AS best,
                  (SELECT COALESCE(SUM(played), 0) FROM duel_ratings d WHERE d.player_id = p.id) AS duels,
                  NULLIF(MAX(COALESCE(MAX(s.submitted_at), 0),
                    (SELECT COALESCE(MAX(updated_at), 0) FROM duel_ratings d WHERE d.player_id = p.id)), 0) AS last,
                  (SELECT COUNT(*) FROM reports r WHERE r.name_key = p.nickname_key) AS reports
             FROM players p LEFT JOIN scores s ON s.player_id = p.id
            WHERE ${where} GROUP BY p.id)
          ORDER BY ${text ? 'instr(nickname_key, ?1) > 1, ' : ''}${order} IS NULL, ${order} ${down}, nickname_key
          LIMIT ?2 OFFSET ?3`,
      )
      .bind(text, limit, offset)
      .all(),
    db.prepare(`SELECT COUNT(*) AS n FROM players p WHERE ${where}`).bind(text).first(),
  ]);
  return {
    total: count.n,
    players: results.map((r) => ({
      name: r.nickname,
      hidden: r.hidden === 1,
      banned: r.banned === 1,
      bot: r.bot === 1,
      platform: r.platform ?? null,
      build: r.app_build ?? null,
      joined: r.created_at,
      last: r.last,
      days: r.days,
      average: r.average,
      best: r.best,
      duels: r.duels,
      reports: r.reports,
    })),
  };
}

/** Everything the server knows about the player called [raw]. */
export async function playerDetail(db, raw, content, now) {
  const { key } = keyOf(raw);
  const p = await db
    .prepare(
      `SELECT p.*, p.id IN (SELECT id FROM bots) AS bot, ${BANNED} AS banned
         FROM players p WHERE p.nickname_key = ?`,
    )
    .bind(key)
    .first();
  const [reported, totals, history, ban] = await Promise.all([
    db.prepare('SELECT * FROM reports WHERE name_key = ? ORDER BY at DESC').bind(key).all(),
    reporterTotals(db),
    db
      .prepare("SELECT * FROM mod_log WHERE kind = 'name' AND target = ? ORDER BY id DESC LIMIT 50")
      .bind(key)
      .all(),
    db.prepare('SELECT at FROM banned_names WHERE name_key = ?').bind(key).first(),
  ]);
  const shared = {
    reports: reported.results.map((r) => ({ ...reportItem(r, totals), place: r.place })),
    log: history.results.map(logRow),
    banned: ban !== null,
  };
  if (!p) return { name: raw, player: false, hidden: false, ...shared };
  const [scores, duels] = await Promise.all([
    db
      .prepare(
        `SELECT day, points, hits, suspect, submitted_at, hit_mask,
                (SELECT COUNT(*) + 1 FROM scores o JOIN players v ON v.id = o.player_id
                  WHERE o.day = s.day AND v.hidden = 0 AND o.points > s.points) AS rank
           FROM scores s WHERE player_id = ? ORDER BY day DESC LIMIT 400`,
      )
      .bind(p.id)
      .all(),
    db
      .prepare('SELECT * FROM duel_ratings WHERE player_id = ? ORDER BY month DESC, mode')
      .bind(p.id)
      .all(),
  ]);
  const rows = scores.results;
  const played = new Set(rows.map((r) => r.day));
  const today = turkeyDayIndex(now);
  let streak = 0;
  for (let d = played.has(today) ? today : today - 1; played.has(d); d--) streak++;
  const wait = p.renamed_at;
  return {
    name: p.nickname,
    player: true,
    id: p.id,
    hidden: p.hidden === 1,
    bot: p.bot === 1,
    platform: p.platform ?? null,
    build: p.app_build ?? null,
    joined: p.created_at,
    renamed: wait ?? null,
    streak,
    questionsPerDay: QUESTIONS_PER_DAY,
    scores: rows.map((r) => ({
      day: r.day,
      points: r.points,
      hits: r.hits,
      rank: r.rank,
      suspect: r.suspect === 1,
      at: r.submitted_at,
      questions:
        r.hit_mask === null
          ? null
          : (content.days[r.day % content.days.length] ?? []).map((id, k) => ({
              id,
              hit: ((r.hit_mask >> k) & 1) === 1,
            })),
    })),
    duels: duels.results.map((d) => ({
      month: d.month,
      mode: d.mode,
      rating: d.rating,
      played: d.played,
      won: d.won,
      drawn: d.drawn,
      average: d.played ? Math.round(d.points / d.played) : 0,
      hitRate: d.answered ? Math.round((100 * d.hits) / d.answered) : 0,
      last: d.updated_at,
    })),
    ...shared,
  };
}

export async function banned(db) {
  const { results } = await db
    .prepare(
      `SELECT b.name_key AS key, b.at, p.nickname,
              (SELECT note FROM mod_log l WHERE l.kind = 'name' AND l.target = b.name_key
                 AND l.action IN ('ban', 'reset_name') ORDER BY l.id DESC LIMIT 1) AS note
         FROM banned_names b LEFT JOIN players p ON p.nickname_key = b.name_key
        ORDER BY b.at DESC LIMIT 500`,
    )
    .all();
  return results.map((r) => ({
    name: r.nickname ?? r.key,
    at: r.at,
    player: r.nickname !== null,
    note: r.note ?? null,
  }));
}

// --- Questions ---

let placeCache = null;

/** Names and coordinates of the cities in distance questions, by id. */
export async function loadPlaces(base, fetchFn) {
  if (placeCache) return placeCache;
  try {
    const response = await fetchFn(new URL('places.json', base), { cf: { cacheTtl: 3600 } });
    const data = await response.json();
    placeCache = new Map([...data.world, ...data.tr].map((p) => [p.id, p]));
    return placeCache;
  } catch {
    return new Map(); // the panel then shows the id only
  }
}

function distanceKm(a, b) {
  const rad = (x) => (x * Math.PI) / 180;
  const h =
    Math.sin(rad(b.lat - a.lat) / 2) ** 2 +
    Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(rad(b.lon - a.lon) / 2) ** 2;
  return Math.round(2 * 6371.0088 * Math.asin(Math.min(1, Math.sqrt(h))));
}

/** The math topics' names where the id's key is not already the word. */
const MATH_NAMES = {
  carpma: 'çarpma', us: 'üs', kok: 'kök', yuzde: 'yüzde', olasilik: 'olasılık', asal: 'asal sayılar',
  toplam: 'toplam serisi', turev: 'türev', ustel: 'üstel', karmasik: 'karmaşık sayılar',
  vektor: 'vektör', sayilar: 'sayılar teorisi', beklenen: 'beklenen değer',
};

/** A question as the panel shows it; [kind] says where it lives. */
async function describe(id, content, places) {
  const q = content.questions.get(id);
  if (q) {
    return {
      id,
      kind: 'bank',
      text: q.text ?? null,
      answer: `${q.answer} ${q.unit}`.trim(),
      value: q.answer,
      unit: q.unit,
      category: q.category ?? null,
      difficulty: q.difficulty,
      dataset: q.dataset,
      source: q.source,
      fact: q.fact,
      dataYear: q.dataYear,
      retired: q.retired,
    };
  }
  const math = parseMathId(id);
  if (math) {
    const { answer, unit } = mathAnswer(id);
    return {
      id,
      kind: 'math',
      text: `Matematik modu: ${MATH_NAMES[math.topic] ?? math.topic}, ${math.level}. düzey`,
      answer: `${answer} ${unit ?? ''}`.trim(),
    };
  }
  const pair = /^dist:(Q\d+):(Q\d+)$/.exec(id);
  if (pair) {
    const known = await places();
    const [a, b] = [known.get(pair[1]), known.get(pair[2])];
    if (a && b) {
      return {
        id,
        kind: 'distance',
        text: `${a.name} ile ${b.name} arası kuş uçuşu kaç kilometredir?`,
        answer: `${distanceKm(a, b)} km`,
      };
    }
  }
  return { id, kind: pair ? 'distance' : 'unknown', text: null, answer: null };
}

/** Reported questions with every report; those without a decision first. */
export async function questionReports(db, content, places, platform) {
  const [{ results }, totals, decided, fixes] = await Promise.all([
    db
      .prepare(
        `SELECT * FROM question_reports r WHERE 1 = 1${onPlatform(platform, 'r')}
          ORDER BY at DESC LIMIT 2000`,
      )
      .all(),
    reporterTotals(db),
    decisions(db, 'question'),
    openFixes(db),
  ]);
  const byId = new Map();
  for (const r of results) {
    const row = byId.get(r.question_id) ?? {
      ...(await describe(r.question_id, content, places)),
      reports: 0,
      reasons: {},
      last: r.at,
      open: (decided.get(r.question_id) ?? 0) < r.at,
      fix: fixes.get(r.question_id) ?? null,
      items: [],
    };
    row.reports++;
    row.reasons[r.reason] = (row.reasons[r.reason] ?? 0) + 1;
    row.items.push({ ...reportItem(r, totals), reason: r.reason });
    byId.set(r.question_id, row);
  }
  return [...byId.values()].sort(openFirst).slice(0, 200);
}

function fixRow(f) {
  return {
    fix: f.id,
    question: f.question_id,
    text: f.text,
    answer: f.answer,
    note: f.note,
    status: f.status,
    result: f.result,
    at: f.at,
    doneAt: f.done_at,
  };
}

async function openFixes(db) {
  const { results } = await db
    .prepare("SELECT * FROM question_fixes WHERE status = 'open' ORDER BY id")
    .all();
  return new Map(results.map((f) => [f.question_id, fixRow(f)]));
}

/** One question: its reports, corrections, and how each of its days went. */
export async function questionDetail(db, content, places, id, now) {
  if (typeof id !== 'string' || !id) throw new AdminError(400, 'bad_question');
  const today = turkeyDayIndex(now);
  const days = [];
  content.days.forEach((set, day) => {
    const k = set.indexOf(id);
    if (k >= 0) days.push({ day, k });
  });
  const [reported, totals, fixes, history] = await Promise.all([
    db
      .prepare('SELECT * FROM question_reports WHERE question_id = ? ORDER BY at DESC')
      .bind(id)
      .all(),
    reporterTotals(db),
    db.prepare('SELECT * FROM question_fixes WHERE question_id = ? ORDER BY id DESC').bind(id).all(),
    db
      .prepare("SELECT * FROM mod_log WHERE kind = 'question' AND target = ? ORDER BY id DESC LIMIT 50")
      .bind(id)
      .all(),
  ]);
  const shown = [];
  for (const { day, k } of days) {
    const row =
      day <= today
        ? await db
            .prepare(
              `SELECT COUNT(*) AS n, SUM((hit_mask >> ${k}) & 1) AS hits
                 FROM scores WHERE day = ? AND hit_mask IS NOT NULL`,
            )
            .bind(day)
            .first()
        : null;
    shown.push({ day, place: k + 1, players: row?.n ?? 0, hits: row?.hits ?? 0, future: day > today });
  }
  return {
    ...(await describe(id, content, places)),
    days: shown,
    reports: reported.results.map((r) => ({ ...reportItem(r, totals), reason: r.reason })),
    fixes: fixes.results.map(fixRow),
    log: history.results.map(logRow),
  };
}

const fold = (text) =>
  text
    .toLocaleLowerCase('tr')
    .replace(/ı/g, 'i')
    .normalize('NFKD')
    .replace(/\p{M}/gu, '');

/** Questions of the bank holding every word of [query], or with that id. */
export function searchQuestions(content, query) {
  const words = fold(String(query ?? '').trim()).split(/\s+/).filter(Boolean);
  const questions = [];
  let total = 0;
  if (words.length > 0) {
    for (const [id, q] of content.questions) {
      const text = `${id} ${fold(q.text ?? '')}`;
      if (!words.every((w) => text.includes(w))) continue;
      total++;
      if (questions.length < 50) {
        questions.push({
          id,
          text: q.text ?? null,
          answer: `${q.answer} ${q.unit}`.trim(),
          category: q.category ?? null,
          retired: q.retired,
        });
      }
    }
  }
  return { total, bank: content.questions.size, questions };
}

// --- The log, the bridge and what waits ---

function logRow(r) {
  return {
    id: r.id,
    at: r.at,
    actor: r.actor,
    action: r.action,
    kind: r.kind,
    target: r.kind === 'question' ? r.target : undefined,
    label: r.label,
    note: r.note,
  };
}

export async function log(db, before) {
  const from = Math.trunc(Number(before)) || Number.MAX_SAFE_INTEGER;
  const { results } = await db
    .prepare('SELECT * FROM mod_log WHERE id < ? ORDER BY id DESC LIMIT 51')
    .bind(from)
    .all();
  return { log: results.slice(0, 50).map(logRow), more: results.length > 50 };
}

/** How much waits for a look: the numbers in the panel's menu. */
export async function counts(db, now) {
  const open = (table, column, kind) =>
    `(SELECT COUNT(*) FROM (SELECT ${column} AS target, MAX(at) AS at FROM ${table} GROUP BY ${column}) t
       WHERE NOT EXISTS (SELECT 1 FROM mod_log l
         WHERE l.kind = '${kind}' AND l.target = t.target AND l.at >= t.at))`;
  return db
    .prepare(
      `SELECT ${open('reports', 'name_key', 'name')} AS reports,
              ${open('question_reports', 'question_id', 'question')} AS questions,
              (SELECT COUNT(*) FROM question_fixes WHERE status = 'open') AS fixes,
              (SELECT COUNT(*) FROM scores s JOIN players p ON p.id = s.player_id
                WHERE s.suspect = 1 AND p.hidden = 0 AND s.day > ?) AS suspects`,
    )
    .bind(turkeyDayIndex(now) - 30)
    .first();
}

export async function bridgeState(db) {
  const key = await db.prepare('SELECT created_at, used_at FROM bridge_key WHERE id = 1').first();
  const { results } = await db
    .prepare("SELECT * FROM mod_log WHERE actor = 'claude' ORDER BY id DESC LIMIT 10")
    .all();
  return {
    key: key ? { created: key.created_at, used: key.used_at } : null,
    recent: results.map(logRow),
  };
}

/** All open work in one reply, for the fortnightly check. */
export async function inbox(db, content, places, now) {
  const [names, questions, suspicious, fixes] = await Promise.all([
    reports(db),
    questionReports(db, content, places),
    suspects(db, 30, now),
    openFixes(db),
  ]);
  return {
    contentVersion: content.version,
    today: turkeyDayIndex(now),
    names: names.filter((r) => r.open),
    questions: questions.filter((r) => r.open),
    suspects: suspicious.filter((r) => !r.hidden),
    fixes: await Promise.all(
      [...fixes.values()].map(async (f) => ({
        ...f,
        current: await describe(f.question, content, places),
      })),
    ),
  };
}

// --- Actions ---

function cleanNote(raw) {
  if (raw === undefined || raw === null || raw === '') return null;
  if (typeof raw !== 'string') throw new AdminError(400, 'bad_note');
  return raw.trim().slice(0, 500) || null;
}

/**
 * Carries out one action: {action, note?} and
 *   name     hide | unhide | ban | unban | dismiss (the reports were not
 *            right: deleted, the player is shown again unless banned) |
 *            reset_name (bans the name, gives its player a neutral one) |
 *            clear_wait (may rename now) | delete_player |
 *            delete_score, clear_suspect (with day)
 *   question dismiss_question (looked at; its reports go) |
 *            fix_question (text?, answer?: a correction for the check) |
 *            close_fix (fix, dropped?: its reports go too)
 *   reporter mute | unmute (12-character code)
 *   -        make_key | drop_key (the bridge key)
 */
export async function perform(db, body, { actor, now, content }) {
  const { action } = body;
  const note = cleanNote(body.note);
  if (actor === 'claude') {
    if (!BRIDGE_ACTIONS.has(action)) throw new AdminError(403, 'not_allowed');
    if (!note) throw new AdminError(400, 'note_needed');
    const { n } = await db
      .prepare("SELECT COUNT(*) AS n FROM mod_log WHERE actor = 'claude' AND at > ?")
      .bind(now - DAY_MS)
      .first();
    if (n >= BRIDGE_DAILY) throw new AdminError(429, 'daily_limit');
  }
  const write = (kind, target, label) =>
    db
      .prepare(
        'INSERT INTO mod_log (at, actor, action, kind, target, label, note) VALUES (?, ?, ?, ?, ?, ?, ?)',
      )
      .bind(now, actor, action, kind, target, label, note)
      .run();

  if (NAME_ACTIONS.has(action)) {
    const { key, name } = keyOf(body.name);
    const before = await db
      .prepare('SELECT nickname FROM players WHERE nickname_key = ?')
      .bind(key)
      .first();
    const result = await act(db, action, body, now);
    // A deleted account leaves no name behind, in the log neither.
    if (action === 'delete_player') {
      await db.prepare("DELETE FROM mod_log WHERE kind = 'name' AND target = ?").bind(key).run();
      await write('name', '-', 'Silinen hesap');
    } else {
      await write('name', key, before?.nickname ?? name);
    }
    return result;
  }
  switch (action) {
    case 'dismiss_question': {
      const id = questionId(body.question);
      await db.prepare('DELETE FROM question_reports WHERE question_id = ?').bind(id).run();
      await write('question', id, (await content()).questions.get(id)?.text ?? id);
      return { question: id };
    }
    case 'fix_question':
      return fixQuestion(db, body, note, await content(), now, write);
    case 'close_fix': {
      const fix = await db
        .prepare("SELECT * FROM question_fixes WHERE id = ? AND status = 'open'")
        .bind(Math.trunc(Number(body.fix)) || 0)
        .first();
      if (!fix) throw new AdminError(404, 'no_fix');
      const status = body.dropped === true ? 'dropped' : 'done';
      await db
        .prepare('UPDATE question_fixes SET status = ?, result = ?, done_at = ? WHERE id = ?')
        .bind(status, note, now, fix.id)
        .run();
      if (status === 'done') {
        await db
          .prepare('DELETE FROM question_reports WHERE question_id = ?')
          .bind(fix.question_id)
          .run();
      }
      await write(
        'question',
        fix.question_id,
        (await content()).questions.get(fix.question_id)?.text ?? fix.question_id,
      );
      return { fix: fix.id, status };
    }
    case 'mute':
    case 'unmute': {
      const code = String(body.reporter ?? '');
      if (!/^[0-9a-f]{12}$/.test(code)) throw new AdminError(400, 'bad_reporter');
      if (action === 'mute') {
        await db
          .prepare(
            `INSERT OR IGNORE INTO muted_reporters (reporter, at)
               SELECT DISTINCT reporter, ?1 FROM
                 (SELECT reporter FROM reports UNION SELECT reporter FROM question_reports)
                WHERE substr(reporter, 1, 12) = ?2`,
          )
          .bind(now, code)
          .run();
      } else {
        await db
          .prepare('DELETE FROM muted_reporters WHERE substr(reporter, 1, 12) = ?')
          .bind(code)
          .run();
      }
      await write('reporter', code, `Bildiren ${code.slice(0, 6)}`);
      return { reporter: code, muted: action === 'mute' };
    }
    case 'make_key': {
      const key = `kb_${hex(crypto.getRandomValues(new Uint8Array(32)))}`;
      await db
        .prepare(
          `INSERT INTO bridge_key (id, hash, created_at, used_at) VALUES (1, ?1, ?2, NULL)
           ON CONFLICT (id) DO UPDATE SET hash = ?1, created_at = ?2, used_at = NULL`,
        )
        .bind(hex(await digest(key)), now)
        .run();
      return { key };
    }
    case 'drop_key':
      await db.prepare('DELETE FROM bridge_key').run();
      return { key: null };
  }
  throw new AdminError(400, 'bad_action');
}

function questionId(id) {
  if (typeof id !== 'string' || !/^[A-Za-z0-9_:.-]{1,80}$/.test(id)) {
    throw new AdminError(400, 'bad_question');
  }
  return id;
}

/** Notes a correction; a new one replaces the question's open one. */
async function fixQuestion(db, body, note, content, now, write) {
  const id = questionId(body.question);
  const q = content.questions.get(id);
  if (!q) throw new AdminError(400, 'not_in_bank');
  const text = typeof body.text === 'string' ? body.text.trim().replace(/\s+/g, ' ') : '';
  const answer = body.answer ?? null;
  if (text.length > 300) throw new AdminError(400, 'bad_text');
  if (answer !== null && !Number.isSafeInteger(answer)) throw new AdminError(400, 'bad_answer');
  const change = {
    text: text && text !== q.text ? text : null,
    answer: answer !== null && answer !== q.answer ? answer : null,
  };
  if (change.text === null && change.answer === null && !note) {
    throw new AdminError(400, 'nothing_to_fix');
  }
  await db.batch([
    db
      .prepare(
        "UPDATE question_fixes SET status = 'dropped', done_at = ? WHERE question_id = ? AND status = 'open'",
      )
      .bind(now, id),
    db
      .prepare('INSERT INTO question_fixes (question_id, text, answer, note, at) VALUES (?, ?, ?, ?, ?)')
      .bind(id, change.text, change.answer, note, now),
  ]);
  await write('question', id, q.text ?? id);
  return { question: id, ...change };
}

/** Applies a name action; returns the name's new state. */
async function act(db, action, body, now) {
  const { key } = keyOf(body.name);
  const run = (sql, ...params) => db.prepare(sql).bind(...params).run();
  const player = () =>
    db.prepare('SELECT id, nickname, hidden FROM players WHERE nickname_key = ?').bind(key).first();
  const needPlayer = async () => {
    const row = await player();
    if (!row) throw new AdminError(404, 'no_player');
    return row;
  };
  switch (action) {
    case 'hide':
    case 'unhide':
      await run(
        'UPDATE players SET hidden = ? WHERE nickname_key = ?',
        action === 'hide' ? 1 : 0,
        key,
      );
      break;
    case 'ban':
      await run('INSERT OR IGNORE INTO banned_names (name_key, at) VALUES (?, ?)', key, now);
      await run('UPDATE players SET hidden = 1 WHERE nickname_key = ?', key);
      break;
    case 'unban':
      await run('DELETE FROM banned_names WHERE name_key = ?', key);
      await run('DELETE FROM reports WHERE name_key = ?', key);
      await run('UPDATE players SET hidden = 0 WHERE nickname_key = ?', key);
      break;
    case 'dismiss':
      await run('DELETE FROM reports WHERE name_key = ?', key);
      await run(
        `UPDATE players SET hidden = 0 WHERE nickname_key = ?1
           AND NOT EXISTS (SELECT 1 FROM banned_names WHERE name_key = ?1)`,
        key,
      );
      break;
    case 'reset_name': {
      const { id } = await needPlayer();
      const name = await freeName(db);
      await run('INSERT OR IGNORE INTO banned_names (name_key, at) VALUES (?, ?)', key, now);
      await run(
        `UPDATE players SET nickname = ?, nickname_key = ?, renamed_at = NULL, hidden = 0
          WHERE id = ?`,
        name,
        nicknameKey(name),
        id,
      );
      return { name, player: true, hidden: false, banned: false, was: body.name };
    }
    case 'clear_wait':
      await run('UPDATE players SET renamed_at = NULL WHERE id = ?', (await needPlayer()).id);
      break;
    case 'delete_score':
    case 'clear_suspect': {
      const { id } = await needPlayer();
      if (!Number.isInteger(body.day)) throw new AdminError(400, 'bad_day');
      await run(
        action === 'delete_score'
          ? 'DELETE FROM scores WHERE player_id = ? AND day = ?'
          : 'UPDATE scores SET suspect = 0 WHERE player_id = ? AND day = ?',
        id,
        body.day,
      );
      break;
    }
    case 'delete_player': {
      const { id } = await needPlayer();
      const bot = await db.prepare('SELECT 1 AS b FROM bots WHERE id = ?').bind(id).first();
      if (bot) throw new AdminError(400, 'is_bot');
      await db.batch([
        db.prepare('DELETE FROM scores WHERE player_id = ?').bind(id),
        db.prepare('DELETE FROM duel_ratings WHERE player_id = ?').bind(id),
        db.prepare('DELETE FROM year_awards WHERE player_id = ?').bind(id),
        db.prepare('DELETE FROM profiles WHERE player_id = ?').bind(id),
        db.prepare('DELETE FROM reports WHERE name_key = ?').bind(key),
        db.prepare('DELETE FROM players WHERE id = ?').bind(id),
      ]);
      break;
    }
  }
  const row = await player();
  const ban = await db
    .prepare('SELECT 1 AS b FROM banned_names WHERE name_key = ?')
    .bind(key)
    .first();
  return {
    name: row?.nickname ?? body.name,
    player: row !== null,
    hidden: row?.hidden === 1,
    banned: ban !== null,
  };
}

/** A neutral name nobody has: "Oyuncu 4821". */
async function freeName(db) {
  for (let digits = 4; digits <= 8; digits++) {
    const n = crypto.getRandomValues(new Uint32Array(1))[0] % 10 ** digits;
    const name = `Oyuncu ${String(n).padStart(digits, '0')}`;
    const taken = await db
      .prepare('SELECT 1 AS t FROM players WHERE nickname_key = ?')
      .bind(nicknameKey(name))
      .first();
    if (!taken) return name;
  }
  throw new AdminError(503, 'busy');
}
