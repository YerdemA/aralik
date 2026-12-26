// Which store's app a request comes from. The app names itself in its
// User-Agent (lib/data/net.dart): "Kabaca-iOS/18", "Kabaca-Android/18";
// before build 18 without the number.

import { turkeyDayIndex } from './days.js';

/** {platform: 'ios' | 'android' | null, build: number | null} of [request]. */
export function appOf(request) {
  const match = /^Kabaca-(iOS|Android)(?:\/(\d{1,6}))?$/.exec(
    request.headers.get('user-agent') ?? '',
  );
  return {
    platform: match ? match[1].toLowerCase() : null,
    build: match?.[2] ? Number(match[2]) : null,
  };
}

/** Remembers the app of player [id]; writes only when it changed. */
export async function noteApp(db, request, id) {
  const { platform, build } = appOf(request);
  if (!platform) return;
  await db
    .prepare(
      `UPDATE players SET platform = ?1, app_build = COALESCE(?2, app_build)
        WHERE id = ?3 AND (platform IS NOT ?1 OR (?2 IS NOT NULL AND app_build IS NOT ?2))`,
    )
    .bind(platform, build, id)
    .run();
}

/** What usage_days counts. Friends' rooms are counted when opened. */
export const USAGE = ['random', 'random_math', 'friend', 'friend_math', 'tournament', 'leave'];

/**
 * Adds one to today's anonymous count of [kind]. Never in the way: a count
 * that fails is lost, the game goes on.
 */
export async function countUse(db, request, kind, now) {
  if (!db) return;
  try {
    await db
      .prepare(
        `INSERT INTO usage_days (day, kind, platform, n) VALUES (?, ?, ?, 1)
         ON CONFLICT (day, kind, platform) DO UPDATE SET n = n + 1`,
      )
      .bind(turkeyDayIndex(now), kind, appOf(request).platform ?? 'unknown')
      .run();
  } catch (e) {
    console.error(e);
  }
}

/**
 * SQL that keeps the rows of [platform] in the table called [alias]:
 * 'ios', 'android', 'unknown' or anything else for all of them.
 */
export function onPlatform(platform, alias) {
  if (platform === 'ios' || platform === 'android') {
    return ` AND ${alias}.platform = '${platform}'`;
  }
  return platform === 'unknown' ? ` AND ${alias}.platform IS NULL` : '';
}
