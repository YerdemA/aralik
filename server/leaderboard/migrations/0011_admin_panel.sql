-- 2026-12-26: run once, before deploying the Worker that uses it:
--   npx wrangler d1 execute kabaca-leaderboard --remote --file=migrations/0011_admin_panel.sql
--
-- The moderation panel's second version (src/admin.js, src/admin_stats.js):
-- which store's app a player or a report came from, anonymous daily counts,
-- a log of moderation, corrections for questions, reporters to ignore and
-- the key of Claude's fortnightly check.
ALTER TABLE players ADD COLUMN platform TEXT;            -- 'ios', 'android'; null: not known yet
ALTER TABLE players ADD COLUMN app_build INTEGER;
ALTER TABLE reports ADD COLUMN platform TEXT;
ALTER TABLE reports ADD COLUMN app_build INTEGER;
ALTER TABLE question_reports ADD COLUMN platform TEXT;
ALTER TABLE question_reports ADD COLUMN app_build INTEGER;

CREATE TABLE IF NOT EXISTS usage_days (
  day INTEGER NOT NULL,
  kind TEXT NOT NULL,
  platform TEXT NOT NULL,
  n INTEGER NOT NULL,
  PRIMARY KEY (day, kind, platform)
);
CREATE TABLE IF NOT EXISTS mod_log (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  at INTEGER NOT NULL,
  actor TEXT NOT NULL,
  action TEXT NOT NULL,
  kind TEXT NOT NULL,
  target TEXT NOT NULL,
  label TEXT NOT NULL,
  note TEXT
);
CREATE INDEX IF NOT EXISTS mod_log_target ON mod_log (kind, target, at);
CREATE INDEX IF NOT EXISTS mod_log_at ON mod_log (at);
CREATE TABLE IF NOT EXISTS question_fixes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id TEXT NOT NULL,
  text TEXT,
  answer INTEGER,
  note TEXT,
  status TEXT NOT NULL DEFAULT 'open',
  result TEXT,
  at INTEGER NOT NULL,
  done_at INTEGER
);
CREATE TABLE IF NOT EXISTS muted_reporters (
  reporter TEXT PRIMARY KEY,
  at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS bridge_key (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  hash TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  used_at INTEGER
);
