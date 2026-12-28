// "Yılın Enleri": one winner per category of each calendar year, settled on
// 1 January and shown to everyone; the winners keep the medals.
//
// The daily clean-up (index.js, 03:00 in Turkey) settles the year that just
// ended the first time it runs in the new one, before old duel months are
// deleted, and never again: a settled year stays as it is. A score for
// 31 December sent after that no longer counts.
//
// What counts is what the boards show: daily scores, and duels with a random
// opponent between accounts (ranked.js); friends' rooms never do. Bots and
// players hidden by moderation cannot win. An award nobody qualifies for is
// not given. The app draws the medals (lib/core/year_awards.dart) and must
// know the kinds.

import { dayIndexOf, QUESTIONS_PER_DAY, turkeyDate, turkeyDayIndex } from './days.js';
import { lookFields } from './look.js';

/** The game's first year (day 0 is 2026-11-01). */
export const FIRST_YEAR = 2026;
/** The most accurate: played on at least this share of the year's days. */
export const SNIPER_MIN_SHARE = 1 / 3;
/** The best share of duels won: at least this many duels. */
export const STRATEGIST_MIN_DUELS = 30;

/**
 * The awards in the order they are announced. [value] is what is compared,
 * null when the player does not qualify; [tie] decides between equals;
 * [shown] is the whole number the app shows (default: value).
 */
export const AWARDS = [
  // Most duels won, knowledge and math together.
  { kind: 'gladiator', value: (p) => p.won || null, tie: (p) => -p.played },
  // Most days finished first.
  { kind: 'wolf', value: (p) => p.firsts || null, tie: (p) => p.points },
  // The largest share of intervals that hit, in percent.
  {
    kind: 'sniper',
    value: (p, year) =>
      p.days > 0 && p.days >= year.days * SNIPER_MIN_SHARE
        ? p.hits / (p.days * QUESTIONS_PER_DAY)
        : null,
    tie: (p) => p.days,
    shown: (v) => Math.round(v * 100),
  },
  // The largest share of duels won, in percent.
  {
    kind: 'strategist',
    value: (p) =>
      p.played >= STRATEGIST_MIN_DUELS && p.won > 0 ? p.won / p.played : null,
    tie: (p) => p.played,
    shown: (v) => Math.round(v * 100),
  },
  // Most math duels won.
  { kind: 'mathematician', value: (p) => p.mathWon || null, tie: (p) => -p.mathPlayed },
  // The best single day; scores still marked suspect do not count.
  { kind: 'record', value: (p) => (p.best > 0 ? p.best : null), tie: (p) => -p.bestAt },
  // Most points over all days.
  { kind: 'treasurer', value: (p) => (p.points > 0 ? p.points : null), tie: (p) => p.days },
  // Most days played.
  { kind: 'marathon', value: (p) => p.days || null, tie: (p) => p.points },
];

/** The year's day indexes {from, to}, and how many the game was played on. */
export function daysOf(year) {
  const from = Math.max(0, dayIndexOf(year, 1, 1));
  const to = dayIndexOf(year + 1, 1, 1) - 1;
  return { from, to, days: to - from + 1 };
}

/** The winners among [players]: [{kind, id, value}], best tie first. */
export function pickWinners(players, year) {
  const winners = [];
  for (const { kind, value, tie, shown } of AWARDS) {
    let best = null;
    for (const p of players) {
      const v = value(p, year);
      if (v === null) continue;
      const t = tie(p);
      if (
        !best ||
        v > best.v ||
        (v === best.v && (t > best.t || (t === best.t && p.id < best.id)))
      ) {
        best = { v, t, id: p.id };
      }
    }
    if (best) {
      winners.push({ kind, id: best.id, value: shown ? shown(best.v) : best.v });
    }
  }
  return winners;
}

/** Everyone who could win: not hidden, not a bot. */
const ELIGIBLE = 'p.hidden = 0 AND p.id NOT IN (SELECT id FROM bots)';

/** The year's sums of every eligible player. */
export async function yearOf(db, year) {
  const { from, to } = daysOf(year);
  const { results: daily } = await db
    .prepare(
      `SELECT player_id AS id, COUNT(*) AS days, SUM(points) AS points, SUM(hits) AS hits,
              SUM(place = 1) AS firsts,
              MAX(CASE WHEN suspect = 0 THEN points END) AS best
         FROM (
           SELECT s.*, ROW_NUMBER() OVER (
                    PARTITION BY s.day
                    ORDER BY s.points DESC, s.submitted_at ASC, s.player_id ASC
                  ) AS place
             FROM scores s JOIN players p ON p.id = s.player_id
            WHERE s.day BETWEEN ? AND ? AND ${ELIGIBLE})
        GROUP BY player_id`,
    )
    .bind(from, to)
    .all();
  // When each player's best was first reached, for equal records.
  const { results: records } = await db
    .prepare(
      `SELECT s.player_id AS id, MIN(s.submitted_at) AS at
         FROM scores s
        WHERE s.day BETWEEN ?1 AND ?2 AND s.suspect = 0
          AND s.points = (SELECT MAX(o.points) FROM scores o JOIN players p ON p.id = o.player_id
                           WHERE o.day BETWEEN ?1 AND ?2 AND o.suspect = 0 AND ${ELIGIBLE})
        GROUP BY s.player_id`,
    )
    .bind(from, to)
    .all();
  const { results: duels } = await db
    .prepare(
      `SELECT r.player_id AS id, SUM(r.played) AS played, SUM(r.won) AS won,
              SUM(CASE WHEN r.mode = 'math' THEN r.played ELSE 0 END) AS mathPlayed,
              SUM(CASE WHEN r.mode = 'math' THEN r.won ELSE 0 END) AS mathWon
         FROM duel_ratings r JOIN players p ON p.id = r.player_id
        WHERE r.month BETWEEN ? AND ? AND ${ELIGIBLE}
        GROUP BY r.player_id`,
    )
    .bind(year * 100 + 1, year * 100 + 12)
    .all();
  const players = new Map();
  const of = (id) => {
    if (!players.has(id)) {
      players.set(id, {
        id, days: 0, points: 0, hits: 0, firsts: 0, best: 0, bestAt: 0,
        played: 0, won: 0, mathPlayed: 0, mathWon: 0,
      });
    }
    return players.get(id);
  };
  for (const row of daily) Object.assign(of(row.id), row, { best: row.best ?? 0 });
  for (const { id, at } of records) if (players.has(id)) of(id).bestAt = at;
  for (const row of duels) Object.assign(of(row.id), row);
  return [...players.values()];
}

/**
 * How many days [playerId] finished first, over all years, counted as the
 * board ranks them (the app opens mascot parts with it). Only days that no
 * longer take scores: yesterday's leader can still change.
 */
export async function firstsOf(db, playerId, now) {
  const row = await db
    .prepare(
      `SELECT COUNT(*) AS n FROM scores s
        WHERE s.player_id = ?1 AND s.day < ?2 AND NOT EXISTS (
          SELECT 1 FROM scores o JOIN players p ON p.id = o.player_id
           WHERE o.day = s.day AND o.player_id != ?1 AND ${ELIGIBLE}
             AND (o.points > s.points OR (o.points = s.points
               AND (o.submitted_at < s.submitted_at
                 OR (o.submitted_at = s.submitted_at AND o.player_id < ?1)))))`,
    )
    .bind(playerId, turkeyDayIndex(now) - 1)
    .first();
  return row.n;
}

/**
 * Settles the year before [now]'s, once. Returns the year, or null when
 * there was nothing to do.
 */
export async function settle(db, now) {
  const year = turkeyDate(now).year - 1;
  if (year < FIRST_YEAR) return null;
  const done = await db
    .prepare('SELECT 1 AS x FROM award_years WHERE year = ?')
    .bind(year)
    .first();
  if (done) return null;
  const winners = pickWinners(await yearOf(db, year), daysOf(year));
  await db.batch([
    db
      .prepare('INSERT INTO award_years (year, settled_at) VALUES (?, ?)')
      .bind(year, now),
    ...winners.map((w) =>
      db
        .prepare(
          // The mascot: the latest one sent with a score, else with a duel.
          `INSERT INTO year_awards (year, kind, player_id, value, look)
           VALUES (?1, ?2, ?3, ?4, COALESCE(
             (SELECT look FROM scores WHERE player_id = ?3 AND look IS NOT NULL
               ORDER BY day DESC LIMIT 1),
             (SELECT look FROM duel_ratings WHERE player_id = ?3 AND look IS NOT NULL
               ORDER BY updated_at DESC LIMIT 1)))`,
        )
        .bind(year, w.kind, w.id, w.value),
    ),
  ]);
  return year;
}

/**
 * GET /v1/awards: the winners of [year] (default: the last settled one with
 * winners), the years there are, and all medals of [viewerId]. `times` is
 * how often that player had won the same award by then: the medal's colour.
 */
export async function awards(db, year, viewerId) {
  const shown = 'JOIN players p ON p.id = a.player_id AND p.hidden = 0';
  const { results: rows } = await db
    .prepare(`SELECT DISTINCT a.year FROM year_awards a ${shown} ORDER BY a.year DESC`)
    .all();
  const years = rows.map((r) => r.year);
  const asked = year ?? years[0] ?? null;
  const order = (a, b) => kindOrder(a.kind) - kindOrder(b.kind);
  const { results: winners } = await db
    .prepare(
      `SELECT a.kind, a.value, a.look, a.player_id, p.nickname,
              (SELECT COUNT(*) FROM year_awards o
                WHERE o.kind = a.kind AND o.player_id = a.player_id AND o.year <= a.year) AS times
         FROM year_awards a ${shown}
        WHERE a.year = ?`,
    )
    .bind(asked)
    .all();
  const { results: own } = await db
    .prepare('SELECT kind, year, value FROM year_awards WHERE player_id = ? ORDER BY year')
    .bind(viewerId)
    .all();
  return {
    year: asked,
    years,
    winners: winners.sort(order).map((w) => ({
      kind: w.kind,
      nickname: w.nickname,
      value: w.value,
      times: w.times,
      ...lookFields(w.look),
      me: w.player_id === viewerId,
    })),
    mine: own.sort((a, b) => order(a, b) || a.year - b.year),
  };
}

function kindOrder(kind) {
  return AWARDS.findIndex((a) => a.kind === kind);
}
