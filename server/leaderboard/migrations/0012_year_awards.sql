-- 2026-12-28: run once, before deploying the Worker that uses it:
--   npx wrangler d1 execute kabaca-leaderboard --remote --file=migrations/0012_year_awards.sql
--
-- "Yılın Enleri" (src/awards.js): the winners of each year, settled by the
-- first clean-up of the next one. Both must be live before the clean-up of
-- 1 January 2027 (03:00 in Turkey), which deletes November's duels.
CREATE TABLE IF NOT EXISTS award_years (
  year INTEGER PRIMARY KEY,
  settled_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS year_awards (
  year INTEGER NOT NULL,
  kind TEXT NOT NULL,
  player_id TEXT NOT NULL,
  value INTEGER NOT NULL,
  look TEXT,
  PRIMARY KEY (year, kind)
);
CREATE INDEX IF NOT EXISTS year_awards_player ON year_awards (player_id);
