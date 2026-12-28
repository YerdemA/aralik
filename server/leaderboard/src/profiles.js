// Public profiles: what a player sees after tapping another player's name
// on a board. The name, the mascot, the yearly medals and the days finished
// first come from the server's own tables; badges and statistics live on the
// phone, so the app sends them (POST /v1/profile).
//
// A hidden profile ("Profilimi gizle") shows the name and the mascot only,
// and its badges and statistics are deleted here, not just left out.

import { cleanLook, lookFields } from './look.js';
import { firstsOf } from './awards.js';
import { turkeyDayIndex } from './days.js';

const MAX_BADGES = 200;
const BADGE = /^[a-z0-9_]{1,40}$/;
/** A daily set is worth 100 points a question, and as many below zero. */
const MAX_DAY_POINTS = 500;
const MAX_COUNT = 1_000_000;

/** The badge ids, or null when [raw] is not a list of them. */
export function cleanBadges(raw) {
  if (!Array.isArray(raw) || raw.length > MAX_BADGES) return null;
  if (!raw.every((id) => typeof id === 'string' && BADGE.test(id))) return null;
  return [...new Set(raw)];
}

/**
 * The statistics with only the known numbers, or null when one is missing
 * or impossible. They are the player's word: nothing is awarded for them.
 */
export function cleanStats(raw, now) {
  if (!raw || typeof raw !== 'object') return null;
  // One day ahead: a phone's date may be before Turkey's or after it.
  const days = turkeyDayIndex(now) + 2;
  const limits = {
    days: [0, days],
    longest_streak: [0, days],
    average: [-MAX_DAY_POINTS, MAX_DAY_POINTS],
    best: [-MAX_DAY_POINTS, MAX_DAY_POINTS],
    answered: [0, MAX_COUNT],
    hits: [0, MAX_COUNT],
    duels: [0, MAX_COUNT],
    duels_won: [0, MAX_COUNT],
    tournaments_won: [0, MAX_COUNT],
  };
  const stats = {};
  for (const [key, [min, max]] of Object.entries(limits)) {
    const n = raw[key];
    if (!Number.isInteger(n) || n < min || n > max) return null;
    stats[key] = n;
  }
  return stats.hits <= stats.answered && stats.duels_won <= stats.duels ? stats : null;
}

/**
 * Keeps [playerId]'s profile. [body].hidden is only sent when the player
 * chose it; otherwise the earlier choice stays, also for a reinstalled app
 * that forgot it. Returns {hidden}, or null for a malformed body.
 */
export async function saveProfile(db, playerId, body, now) {
  if (body.hidden !== undefined && typeof body.hidden !== 'boolean') return null;
  const old = await db
    .prepare('SELECT hidden FROM profiles WHERE player_id = ?')
    .bind(playerId)
    .first();
  const hidden = body.hidden ?? old?.hidden === 1;
  const badges = hidden ? null : cleanBadges(body.badges);
  const stats = hidden ? null : cleanStats(body.stats, now);
  if (!hidden && (!badges || !stats)) return null;
  // Without a choice of its own, the write keeps a hide that arrived since
  // the read above.
  const { hidden: kept } = await db
    .prepare(
      `INSERT INTO profiles (player_id, hidden, look, badges, stats, updated_at)
         VALUES (?1, ?2, ?3, ?4, ?5, ?6)
       ON CONFLICT (player_id) DO UPDATE SET
         hidden = CASE WHEN ?7 THEN excluded.hidden ELSE profiles.hidden END,
         look = excluded.look,
         badges = CASE WHEN NOT ?7 AND profiles.hidden THEN NULL ELSE excluded.badges END,
         stats = CASE WHEN NOT ?7 AND profiles.hidden THEN NULL ELSE excluded.stats END,
         updated_at = excluded.updated_at
       RETURNING hidden`,
    )
    .bind(
      playerId,
      hidden ? 1 : 0,
      cleanLook(body.look),
      badges && JSON.stringify(badges),
      stats && JSON.stringify(stats),
      now,
      body.hidden === undefined ? 0 : 1,
    )
    .first();
  return { hidden: kept === 1 };
}

/**
 * The profile others see under the name with [key], or null when there is
 * none (also for a name the moderator, or reports, took off the boards).
 * `badges` and `stats` are null until the player's app sent them.
 */
export async function profileOf(db, key, now) {
  const row = await db
    .prepare(
      `SELECT p.id, p.nickname, r.hidden, r.badges, r.stats,
              COALESCE(r.look,
                (SELECT look FROM scores WHERE player_id = p.id AND look IS NOT NULL
                  ORDER BY day DESC LIMIT 1),
                (SELECT look FROM duel_ratings WHERE player_id = p.id AND look IS NOT NULL
                  ORDER BY updated_at DESC LIMIT 1)) AS look
         FROM players p LEFT JOIN profiles r ON r.player_id = p.id
        WHERE p.nickname_key = ? AND p.hidden = 0`,
    )
    .bind(key)
    .first();
  if (!row) return null;
  const shown = { nickname: row.nickname, ...lookFields(row.look) };
  if (row.hidden === 1) return { ...shown, hidden: true };
  const { results: medals } = await db
    .prepare('SELECT kind, year FROM year_awards WHERE player_id = ? ORDER BY year')
    .bind(row.id)
    .all();
  return {
    ...shown,
    hidden: false,
    medals,
    firsts: await firstsOf(db, row.id, now),
    badges: row.badges && JSON.parse(row.badges),
    stats: row.stats && JSON.parse(row.stats),
  };
}
