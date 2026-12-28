-- Run once, before deploying the Worker that uses it:
--   npx wrangler d1 execute kabaca-leaderboard --remote --file=migrations/0013_profiles.sql
--
-- Public profiles (src/profiles.js): badges and statistics the app sent.
CREATE TABLE IF NOT EXISTS profiles (
  player_id TEXT PRIMARY KEY,
  hidden INTEGER NOT NULL DEFAULT 0, -- 1: "Profilimi gizle"; badges and stats are null
  look TEXT,                     -- mascot code when last sent
  badges TEXT,                   -- JSON list of badge ids
  stats TEXT,                    -- JSON object, see cleanStats in src/profiles.js
  updated_at INTEGER NOT NULL
);
