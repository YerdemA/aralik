-- 2026-12-06: bots hit less (src/bot.js): every hit rate made before is cut
-- to five sixths. Persona v 3 marks a cut one; v 2 was cut to two thirds by
-- the first draft of this file and is raised to five sixths (× 5/4).
-- Running this twice does no harm:
--   npx wrangler d1 execute kabaca-leaderboard --remote --file=migrations/0008_bot_hit.sql

UPDATE bots
   SET persona = json_set(
         json_set(persona, '$.hit',
           round(json_extract(persona, '$.hit') * 5.0 / 6, 2)),
         '$.v', 3)
 WHERE json_extract(persona, '$.v') IS NULL;

UPDATE bots
   SET persona = json_set(
         json_set(persona, '$.hit',
           round(json_extract(persona, '$.hit') * 5.0 / 4, 2)),
         '$.v', 3)
 WHERE json_extract(persona, '$.v') = 2;
