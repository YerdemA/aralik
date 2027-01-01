// The player's mascot (lib/core/mascot_look.dart): nine digits, one per
// feature, as 1.2.0 knows them. A look with newer parts has the nearest such
// look first, then its own options: one base-36 character per feature. The
// server only checks and passes it on, so opponents draw it.

// Options per digit: gender, skin, beard, moustache, hair, hat, eyes,
// glasses, hair colour. Must match MascotLook._sizes in the app.
const SIZES = [2, 3, 5, 5, 4, 4, 4, 6, 5];
// The same with today's options, then outfit and extra: the lengths of the
// app's MascotFeature options.
const FULL_SIZES = [2, 3, 7, 7, 8, 16, 6, 15, 9, 14, 13];

function valid(text, sizes) {
  return (
    text.length === sizes.length &&
    /^[0-9a-z]*$/.test(text) &&
    sizes.every((size, i) => parseInt(text[i], 36) < size)
  );
}

/** [raw] when it is a valid mascot code, else null. */
export function cleanLook(raw) {
  if (typeof raw !== 'string') return null;
  const classic = raw.slice(0, SIZES.length);
  if (!valid(classic, SIZES)) return null;
  const full = raw.slice(SIZES.length);
  return full === '' || valid(full, FULL_SIZES) ? raw : null;
}

/**
 * A mascot code as messages carry it: `look` is what every app can draw,
 * and `look2`, only for a look with newer parts, the whole code. 1.2.0
 * reads just the first.
 */
export function lookFields(code) {
  if (!code) return { look: null };
  const look = code.slice(0, SIZES.length);
  return code === look ? { look } : { look, look2: code };
}

/**
 * SQL for the mascot of the player whose id is [id] (a column or ?n), as it
 * is now: the last one their app sent, with the profile (on every change,
 * from 1.3.0 on), a score or a ranked duel. Null when none ever came. Every
 * table draws this one, so a new mascot shows on old rows too, like a new
 * name does.
 */
export function latestLook(id) {
  return `(SELECT look FROM (
      SELECT look, updated_at AS at FROM profiles WHERE player_id = ${id}
      UNION ALL SELECT look, submitted_at FROM scores WHERE player_id = ${id}
      UNION ALL SELECT look, updated_at FROM duel_ratings WHERE player_id = ${id})
    WHERE look IS NOT NULL ORDER BY at DESC LIMIT 1)`;
}

/** The same for a duel's two seats: `looks` and, when needed, `looks2`. */
export function looksOf(codes) {
  const fields = codes.map(lookFields);
  const looks = fields.map((f) => f.look);
  return fields.some((f) => f.look2)
    ? { looks, looks2: fields.map((f) => f.look2 ?? f.look) }
    : { looks };
}
