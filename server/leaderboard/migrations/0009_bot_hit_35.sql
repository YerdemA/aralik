-- 2026-12-16: bots hit 35 % less (src/bot.js): every v 3 hit rate is cut to
-- 0.65 of itself and marked v 4. Run after 0008 (which brings older bots to
-- v 3). Running this twice does no harm:
--   npx wrangler d1 execute kabaca-leaderboard --remote --file=migrations/0009_bot_hit_35.sql

UPDATE bots
   SET persona = json_set(
         json_set(persona, '$.hit',
           round(json_extract(persona, '$.hit') * 0.65, 2)),
         '$.v', 4)
 WHERE json_extract(persona, '$.v') = 3;
