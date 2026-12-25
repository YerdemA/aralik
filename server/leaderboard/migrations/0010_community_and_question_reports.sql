-- 2026-12-25: run once, before deploying the Worker that uses it:
--   npx wrangler d1 execute kabaca-leaderboard --remote --file=migrations/0010_community_and_question_reports.sql
--
-- 1. Which of the day's five questions a score hit, for "Herkes ne dedi?"
--    (GET /v1/day/{n}/stats). Bit k is question k of the set; null for
--    scores sent before this date.
-- 2. Questions players reported as wrong ("Bu soruda hata var").
ALTER TABLE scores ADD COLUMN hit_mask INTEGER;

CREATE TABLE IF NOT EXISTS question_reports (
  question_id TEXT NOT NULL,
  reason TEXT NOT NULL,          -- answer, unclear, outdated or typo
  reporter TEXT NOT NULL,        -- salted hash of the IP
  at INTEGER NOT NULL,
  PRIMARY KEY (question_id, reporter)
);
CREATE INDEX IF NOT EXISTS question_reports_at ON question_reports (at);
