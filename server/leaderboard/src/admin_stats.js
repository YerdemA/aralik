// The panel's statistics (GET /v1/admin/overview): counted from what the
// leaderboard already keeps, plus the anonymous daily counts of usage_days.
//
// Only players who joined the leaderboard appear here: the app sends nothing
// for the others. Duel bots are left out everywhere.

import { turkeyDayIndex } from './days.js';
import { monthOf } from './ranked.js';
import { onPlatform } from './platform.js';

const DAY_MS = 24 * 60 * 60 * 1000;
const EPOCH_UTC = Date.UTC(2026, 10, 1);
const TURKEY_OFFSET_MS = 3 * 60 * 60 * 1000;
const COHORT_WEEKS = 8;
/** Fewer answers than this say nothing about a question. */
const QUESTION_MIN = 5;

const NOT_BOT = 'p.id NOT IN (SELECT id FROM bots)';
/** SQL for the Turkish day index of a time in ms; days before 0 are -1. */
const dayOf = (column) =>
  `(CASE WHEN ${column} < ${EPOCH_UTC - TURKEY_OFFSET_MS} THEN -1
     ELSE CAST(${column} - ${EPOCH_UTC - TURKEY_OFFSET_MS} AS INTEGER) / ${DAY_MS} END)`;

/** The value below which the share [p] of [groups] ([value, n] ascending) lies. */
export function quantile(groups, p) {
  const total = groups.reduce((sum, [, n]) => sum + n, 0);
  if (total === 0) return null;
  let seen = 0;
  for (const [value, n] of groups) {
    seen += n;
    if (seen >= p * total) return value;
  }
  return groups.at(-1)[0];
}

export async function overview(db, content, { range, platform }, now) {
  const today = turkeyDayIndex(now);
  const span = [7, 30, 90].includes(range) ? range : today + 1;
  const from = Math.max(0, today - span + 1);
  // The same length of time before; none for "all" or before the first day.
  const before = range !== 0 && from - span >= 0 ? from - span : null;
  const on = onPlatform(platform, 'p');
  const start = EPOCH_UTC - TURKEY_OFFSET_MS;
  const all = async (sql, ...params) => (await db.prepare(sql).bind(...params).all()).results;
  const first = (sql, ...params) => db.prepare(sql).bind(...params).first();
  const joined = `FROM scores s JOIN players p ON p.id = s.player_id WHERE 1 = 1${on}`;
  const actives = (a, b) =>
    first(
      `SELECT COUNT(DISTINCT s.player_id) AS players, COUNT(*) AS sets, ROUND(AVG(s.points), 1) AS average,
              SUM(s.hits) AS hits ${joined} AND s.day BETWEEN ? AND ?`,
      a,
      b,
    );
  const joins = (a, b) =>
    first(
      `SELECT COUNT(*) AS n FROM players p WHERE ${NOT_BOT}${on} AND p.created_at >= ? AND p.created_at < ?`,
      start + a * DAY_MS,
      start + (b + 1) * DAY_MS,
    );
  const usageOn =
    platform === 'ios' || platform === 'android' || platform === 'unknown'
      ? ` AND platform = '${platform}'`
      : '';

  const [
    total, stores, builds, groups, joinDays, active, activeBefore, joinsNow, joinsBefore,
    week, hours, cohortSizes, cohortPlays, masks, duels, usage,
  ] = await Promise.all([
    first(
      `SELECT COUNT(*) AS players, SUM(p.hidden) AS hidden,
              SUM(NOT EXISTS (SELECT 1 FROM scores s WHERE s.player_id = p.id)) AS never
         FROM players p WHERE ${NOT_BOT}${on}`,
    ),
    all(
      `SELECT COALESCE(p.platform, 'unknown') AS platform, COUNT(*) AS players,
              SUM(EXISTS (SELECT 1 FROM scores s WHERE s.player_id = p.id AND s.day > ?)) AS active
         FROM players p WHERE ${NOT_BOT} GROUP BY 1`,
      today - 7,
    ),
    all(
      `SELECT p.app_build AS build, COALESCE(p.platform, 'unknown') AS platform, COUNT(*) AS n
         FROM players p WHERE p.app_build IS NOT NULL${on} GROUP BY 1, 2 ORDER BY 1 DESC LIMIT 12`,
    ),
    all(
      `SELECT s.day, s.points, COUNT(*) AS n, SUM(s.hits) AS hits,
              SUM(p.platform = 'ios') AS ios, SUM(p.platform = 'android') AS android ${joined}
          AND s.day BETWEEN ? AND ? GROUP BY s.day, s.points ORDER BY s.day, s.points`,
      from,
      today,
    ),
    all(
      `SELECT ${dayOf('p.created_at')} AS day, COUNT(*) AS n,
              SUM(p.platform = 'ios') AS ios, SUM(p.platform = 'android') AS android
         FROM players p WHERE ${NOT_BOT}${on} AND p.created_at >= ? GROUP BY 1`,
      start + from * DAY_MS,
    ),
    actives(from, today),
    before === null ? null : actives(before, from - 1),
    joins(from, today),
    before === null ? null : joins(before, from - 1),
    actives(today - 6, today),
    all(
      `SELECT (CAST(s.submitted_at + ${TURKEY_OFFSET_MS} AS INTEGER) / 3600000) % 24 AS hour, COUNT(*) AS n ${joined}
          AND s.day BETWEEN ? AND ? GROUP BY 1`,
      from,
      today,
    ),
    all(
      `SELECT ${dayOf('p.created_at')} / 7 AS week, COUNT(*) AS n
         FROM players p WHERE ${NOT_BOT}${on} AND p.created_at >= ${start} GROUP BY 1`,
    ),
    all(
      `SELECT ${dayOf('p.created_at')} / 7 AS week, s.day / 7 AS played, COUNT(DISTINCT p.id) AS n
         FROM players p JOIN scores s ON s.player_id = p.id
        WHERE ${NOT_BOT}${on} AND p.created_at >= ${start} GROUP BY 1, 2`,
    ),
    all(
      `SELECT s.day, COUNT(*) AS n, ${[0, 1, 2, 3, 4]
        .map((k) => `SUM((s.hit_mask >> ${k}) & 1) AS q${k}`)
        .join(', ')} ${joined} AND s.hit_mask IS NOT NULL AND s.day BETWEEN ? AND ? GROUP BY s.day`,
      from,
      today,
    ),
    all(
      `SELECT d.month, d.mode, SUM(b.id IS NULL) AS players,
              SUM(CASE WHEN b.id IS NULL THEN d.played ELSE 0 END) AS played,
              SUM(CASE WHEN b.id IS NULL THEN 0 ELSE d.played END) AS bots,
              SUM(CASE WHEN b.id IS NULL THEN d.hits ELSE 0 END) AS hits,
              SUM(CASE WHEN b.id IS NULL THEN d.answered ELSE 0 END) AS answered
         FROM duel_ratings d JOIN players p ON p.id = d.player_id LEFT JOIN bots b ON b.id = d.player_id
        WHERE (b.id IS NOT NULL OR 1 = 1${on}) GROUP BY d.month, d.mode ORDER BY d.month DESC, d.mode`,
    ),
    all(
      `SELECT kind, SUM(n) AS n, MIN(day) AS since FROM usage_days
        WHERE day BETWEEN ? AND ?${usageOn} GROUP BY kind`,
      from,
      today,
    ),
  ]);

  const joinsByDay = new Map(joinDays.map((r) => [r.day, r]));
  const groupsByDay = Map.groupBy(groups, (r) => r.day);
  const days = [];
  for (let day = from; day <= today; day++) {
    const rows = groupsByDay.get(day) ?? [];
    const points = rows.map((r) => [r.points, r.n]);
    const sum = (key) => rows.reduce((s, r) => s + (r[key] ?? 0), 0);
    const join = joinsByDay.get(day);
    days.push({
      day,
      players: sum('n'),
      ios: sum('ios'),
      android: sum('android'),
      hits: sum('hits'),
      low: quantile(points, 0.25),
      median: quantile(points, 0.5),
      high: quantile(points, 0.75),
      joined: join?.n ?? 0,
      joinedIos: join?.ios ?? 0,
      joinedAndroid: join?.android ?? 0,
    });
  }

  // Points in steps of 50: 0–49, …, 450–500.
  const spread = Array.from({ length: 10 }, () => 0);
  for (const r of groups) spread[Math.min(9, Math.floor(r.points / 50))] += r.n;

  const thisWeek = Math.floor(today / 7);
  const plays = new Map(cohortPlays.map((r) => [`${r.week}:${r.played}`, r.n]));
  const cohorts = cohortSizes
    .filter((c) => c.week > thisWeek - COHORT_WEEKS)
    .sort((a, b) => b.week - a.week)
    .map((c) => ({
      from: c.week * 7,
      players: c.n,
      weeks: Array.from(
        { length: thisWeek - c.week + 1 },
        (_, k) => plays.get(`${c.week}:${c.week + k}`) ?? 0,
      ),
    }));

  const questions = masks
    .filter((r) => r.n >= QUESTION_MIN)
    .flatMap((r) =>
      (content.days[r.day % content.days.length] ?? []).map((id, k) => ({
        id,
        text: content.questions.get(id)?.text ?? id,
        day: r.day,
        players: r.n,
        rate: Math.round((100 * r[`q${k}`]) / r.n),
      })),
    )
    .sort((a, b) => a.rate - b.rate);

  const month = monthOf(now);
  return {
    today,
    from,
    days,
    contentVersion: content.version,
    totals: {
      players: total.players,
      hidden: total.hidden ?? 0,
      never: total.never ?? 0,
      active7: week.players,
      playedToday: days.at(-1).players,
    },
    period: {
      active: active.players,
      sets: active.sets,
      average: active.average,
      hitRate: active.sets ? Math.round((100 * active.hits) / (5 * active.sets)) : null,
      joined: joinsNow.n,
    },
    previous:
      before === null
        ? null
        : {
            active: activeBefore.players,
            sets: activeBefore.sets,
            average: activeBefore.average,
            hitRate: activeBefore.sets
              ? Math.round((100 * activeBefore.hits) / (5 * activeBefore.sets))
              : null,
            joined: joinsBefore.n,
          },
    stores: Object.fromEntries(
      stores.map((s) => [s.platform, { players: s.players, active: s.active }]),
    ),
    builds,
    spread,
    hours: Array.from({ length: 24 }, (_, h) => hours.find((r) => r.hour === h)?.n ?? 0),
    cohorts,
    hardest: questions.slice(0, 5),
    easiest: questions.length > 5 ? questions.slice(-5).reverse() : [],
    duels: duels.map((d) => ({
      month: d.month,
      current: d.month === month,
      mode: d.mode,
      players: d.players,
      played: d.played,
      // Every duel has two rows, and a bot's opponent is always a player.
      matches: usageOn ? null : Math.round((d.played + d.bots) / 2),
      bots: usageOn ? null : d.bots,
      hitRate: d.answered ? Math.round((100 * d.hits) / d.answered) : null,
    })),
    usage: Object.fromEntries(usage.map((u) => [u.kind, u.n])),
    usageSince: usage.length ? Math.min(...usage.map((u) => u.since)) : null,
  };
}
