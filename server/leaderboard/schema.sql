-- Kabaca leaderboard (Cloudflare D1). Safe to run again.

CREATE TABLE IF NOT EXISTS players (
  id TEXT PRIMARY KEY,           -- random UUID
  token_hash TEXT NOT NULL,      -- SHA-256 of the app's secret token
  nickname TEXT NOT NULL,
  nickname_key TEXT NOT NULL UNIQUE,
  created_at INTEGER NOT NULL,   -- ms since epoch
  device_hash TEXT,              -- SHA-256 of the app's device key; null for old apps
  renamed_at INTEGER,            -- last nickname change (ms); null = never
  hidden INTEGER NOT NULL DEFAULT 0, -- 1: left off the board for everyone else
  platform TEXT,                 -- 'ios' or 'android' (src/platform.js); null: not known yet
  app_build INTEGER              -- the app's build number; null before build 18
);
CREATE UNIQUE INDEX IF NOT EXISTS players_device
  ON players (device_hash) WHERE device_hash IS NOT NULL;

-- One row per player and day: each day is its own board.
CREATE TABLE IF NOT EXISTS scores (
  day INTEGER NOT NULL,          -- day index, 0 = 2026-11-01
  player_id TEXT NOT NULL,
  points INTEGER NOT NULL,
  hits INTEGER NOT NULL,
  submitted_at INTEGER NOT NULL,
  suspect INTEGER NOT NULL DEFAULT 0,  -- 1: points at or above SUSPECT_POINTS
  look TEXT,                     -- mascot code sent with the score; the tables show
                                 -- the player's latest (latestLook in src/look.js)
  hit_mask INTEGER,              -- bit k: question k of the set was a hit;
                                 -- null for scores from before 2026-12-25
  PRIMARY KEY (day, player_id)
);
CREATE INDEX IF NOT EXISTS scores_rank
  ON scores (day, points DESC, submitted_at, player_id);
CREATE INDEX IF NOT EXISTS scores_player ON scores (player_id);

-- Registrations per hashed IP, for the rate limit; kept one day.
CREATE TABLE IF NOT EXISTS register_log (
  ip_hash TEXT NOT NULL,
  at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS register_log_ip ON register_log (ip_hash, at);

-- Days a device sent a score for, under any account: a reinstalled app
-- cannot send the same day again. Not linked to a nickname; kept 3 days
-- (scores are accepted for yesterday, today and tomorrow only).
CREATE TABLE IF NOT EXISTS device_days (
  device_hash TEXT NOT NULL,
  day INTEGER NOT NULL,
  PRIMARY KEY (device_hash, day)
);

-- Reports of names other players see (App Store guideline 1.2). One row
-- per name and reporter (a salted hash of the IP, not linked to anything
-- else); kept 30 days, the last 7 count towards hiding. Reviewed in /admin.
CREATE TABLE IF NOT EXISTS reports (
  name_key TEXT NOT NULL,
  nickname TEXT NOT NULL,
  place TEXT NOT NULL,           -- board, duel or tournament
  reporter TEXT NOT NULL,
  at INTEGER NOT NULL,
  platform TEXT,                 -- of the reporting app, as in players
  app_build INTEGER,
  PRIMARY KEY (name_key, reporter)
);
CREATE INDEX IF NOT EXISTS reports_at ON reports (at);

-- Questions players reported as wrong ("Bu soruda hata var"): one row per
-- question and reporter (a salted hash of the IP); kept 30 days. Reviewed in
-- the moderation panel (/admin).
CREATE TABLE IF NOT EXISTS question_reports (
  question_id TEXT NOT NULL,
  reason TEXT NOT NULL,          -- answer, unclear, outdated or typo
  reporter TEXT NOT NULL,
  at INTEGER NOT NULL,
  platform TEXT,
  app_build INTEGER,
  PRIMARY KEY (question_id, reporter)
);
CREATE INDEX IF NOT EXISTS question_reports_at ON question_reports (at);

-- Names the moderator banned: they cannot be taken, nor used in duels or
-- tournaments.
CREATE TABLE IF NOT EXISTS banned_names (
  name_key TEXT PRIMARY KEY,
  at INTEGER NOT NULL
);

-- Monthly ranked duels (src/ranked.js): one row per month, mode and
-- player who joined the leaderboard; the year's months are kept for its
-- awards, and the month before this one.
CREATE TABLE IF NOT EXISTS duel_ratings (
  month INTEGER NOT NULL,        -- YYYYMM in Turkey time
  mode TEXT NOT NULL,            -- 'bank' (knowledge) or 'math'
  player_id TEXT NOT NULL,
  rating INTEGER NOT NULL,
  played INTEGER NOT NULL,
  won INTEGER NOT NULL,
  drawn INTEGER NOT NULL,
  points INTEGER NOT NULL,       -- sum of the player's match totals
  hits INTEGER NOT NULL,
  answered INTEGER NOT NULL,
  look TEXT,                     -- mascot code last used (see scores.look)
  updated_at INTEGER NOT NULL,
  PRIMARY KEY (month, mode, player_id)
);
CREATE INDEX IF NOT EXISTS duel_ratings_rank
  ON duel_ratings (month, mode, rating DESC, updated_at, player_id);
CREATE INDEX IF NOT EXISTS duel_ratings_player ON duel_ratings (player_id);

-- Duel bots (src/bot.js): an opponent for a player who waits alone. Each
-- also has a players row (unique name, monthly table).
CREATE TABLE IF NOT EXISTS bots (
  id TEXT PRIMARY KEY,           -- also its players.id
  nickname TEXT NOT NULL,
  look TEXT NOT NULL,            -- mascot code
  persona TEXT NOT NULL,         -- JSON: hit rate, reactions, rematches
  busy_until INTEGER NOT NULL,   -- ms; in a room until then (0: free)
  created_at INTEGER NOT NULL
);

-- Anonymous daily counts for the panel: how many rooms were opened, random
-- opponents looked for, accounts closed. Numbers only, no player.
CREATE TABLE IF NOT EXISTS usage_days (
  day INTEGER NOT NULL,
  kind TEXT NOT NULL,            -- see USAGE in src/platform.js
  platform TEXT NOT NULL,        -- 'ios', 'android' or 'unknown'
  n INTEGER NOT NULL,
  PRIMARY KEY (day, kind, platform)
);

-- What the moderator, or Claude's check, did; kept 180 days.
CREATE TABLE IF NOT EXISTS mod_log (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  at INTEGER NOT NULL,
  actor TEXT NOT NULL,           -- 'panel' or 'claude'
  action TEXT NOT NULL,
  kind TEXT NOT NULL,            -- 'name', 'question' or 'reporter'
  target TEXT NOT NULL,          -- name key, question id or reporter code
  label TEXT NOT NULL,           -- as shown
  note TEXT
);
CREATE INDEX IF NOT EXISTS mod_log_target ON mod_log (kind, target, at);
CREATE INDEX IF NOT EXISTS mod_log_at ON mod_log (at);

-- Corrections the moderator asked for. The bank lives in the repository, so
-- Claude's check applies them there (tools/bridge.py) and closes them here.
CREATE TABLE IF NOT EXISTS question_fixes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id TEXT NOT NULL,
  text TEXT,                     -- null: unchanged
  answer INTEGER,                -- null: unchanged
  note TEXT,
  status TEXT NOT NULL DEFAULT 'open',  -- open, done or dropped
  result TEXT,                   -- what was done, e.g. the pull request
  at INTEGER NOT NULL,
  done_at INTEGER
);

-- Reporters whose reports are no longer taken.
CREATE TABLE IF NOT EXISTS muted_reporters (
  reporter TEXT PRIMARY KEY,
  at INTEGER NOT NULL
);

-- The key of Claude's fortnightly check: its SHA-256, made in the panel.
CREATE TABLE IF NOT EXISTS bridge_key (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  hash TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  used_at INTEGER
);

-- "Yılın Enleri" (src/awards.js): years already settled, and each year's
-- winner per category. Kept for good; gone when the player leaves.
CREATE TABLE IF NOT EXISTS award_years (
  year INTEGER PRIMARY KEY,
  settled_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS year_awards (
  year INTEGER NOT NULL,
  kind TEXT NOT NULL,            -- see AWARDS in src/awards.js
  player_id TEXT NOT NULL,
  value INTEGER NOT NULL,        -- the number shown: wins, days, points, %
  look TEXT,                     -- mascot code when settled, if no later one is known
  PRIMARY KEY (year, kind)
);
CREATE INDEX IF NOT EXISTS year_awards_player ON year_awards (player_id);

-- Public profiles (src/profiles.js): badges and statistics the app sent;
-- gone when the player leaves.
CREATE TABLE IF NOT EXISTS profiles (
  player_id TEXT PRIMARY KEY,
  hidden INTEGER NOT NULL DEFAULT 0, -- 1: "Profilimi gizle"; badges and stats are null
  look TEXT,                     -- mascot code when last sent
  badges TEXT,                   -- JSON list of badge ids
  stats TEXT,                    -- JSON object, see cleanStats in src/profiles.js
  updated_at INTEGER NOT NULL
);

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
