-- 2026-12-06: duel bots (src/bot.js). Run once on a database created
-- before this date (schema.sql already has it for a new one):
--   npx wrangler d1 execute kabaca-leaderboard --remote --file=migrations/0007_bots.sql
-- The three hand-made bots are added by the lobby the first time it needs
-- one (bot.seed).

CREATE TABLE IF NOT EXISTS bots (
  id TEXT PRIMARY KEY,           -- also its players.id
  nickname TEXT NOT NULL,
  look TEXT NOT NULL,            -- mascot code
  persona TEXT NOT NULL,         -- JSON: hit rate, reactions, rematches
  busy_until INTEGER NOT NULL,   -- ms; in a room until then (0: free)
  created_at INTEGER NOT NULL
);
