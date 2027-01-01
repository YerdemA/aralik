-- Run once, before deploying the Worker that uses it:
--   npx wrangler d1 execute kabaca-leaderboard --remote --file=migrations/0014_backups.sql

-- The progress of players who chose to back it up (src/backup.js): what
-- their phone keeps, compressed by the app and never read here. Lives on
-- one phone at a time; deleted by the player, or 24 months after last use.
CREATE TABLE IF NOT EXISTS backups (
  id TEXT PRIMARY KEY,           -- made by the app
  key_hash TEXT NOT NULL,        -- SHA-256 of the key the phone holds
  code_hash TEXT NOT NULL UNIQUE, -- SHA-256 of the transfer code
  device_hash TEXT,              -- the phone it lives on, as in players
  player_id TEXT,                -- its leaderboard account, if joined
  format INTEGER NOT NULL,       -- of data; an older app cannot take it
  summary TEXT NOT NULL,         -- JSON: name, streak, days, badges
  data TEXT NOT NULL,            -- gzip, base64
  created_at INTEGER NOT NULL,
  saved_at INTEGER NOT NULL,
  seen_at INTEGER NOT NULL,      -- last use (once a day)
  moved_at INTEGER,              -- last move to another phone
  prev_key_hash TEXT,            -- of the phone it left, for taking it back (7 days)
  prev_code_hash TEXT            -- the used code, to say so (7 days)
);
CREATE INDEX IF NOT EXISTS backups_device ON backups (device_hash);
CREATE INDEX IF NOT EXISTS backups_player ON backups (player_id);
CREATE INDEX IF NOT EXISTS backups_prev_code ON backups (prev_code_hash);

-- Moves to another phone, for their limit; kept 30 days.
CREATE TABLE IF NOT EXISTS backup_moves (
  backup_id TEXT NOT NULL,
  at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS backup_moves_id ON backup_moves (backup_id, at);

-- New backups per hashed IP, for the rate limit; kept one day.
CREATE TABLE IF NOT EXISTS backup_new (
  ip_hash TEXT NOT NULL,
  at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS backup_new_at ON backup_new (at);
