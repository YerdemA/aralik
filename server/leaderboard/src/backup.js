// The player's progress, kept so that it can go on on another phone.
//
// The app makes everything secret itself: an id, a key that proves a later
// request comes from the phone the progress lives on, and the transfer code
// ("taşıma kodu") the player types on the next phone. Only hashes of the
// key and the code are kept. Because the app chose them, each request can be
// repeated after a lost answer without doing its work twice.
//
// Progress lives on one phone. Taking it to another gives it a new key and
// a new code, so the phone it left finds its key refused ("moved") and
// closes its copy; for UNDO_DAYS that phone's old key can take it back.
// The leaderboard account goes along: one account per device stays true.
//
// The data is the app's own (gzip, base64); the server never reads it, and
// no score, medal or ranking is ever computed from it.

import { HttpError, randomToken, sha256 } from './util.js';
import { turkeyDayIndex } from './days.js';

const DAY_MS = 24 * 60 * 60 * 1000;
/** How long the phone the progress left may take it back. */
export const UNDO_DAYS = 7;
/** Moves to another phone within MOVE_DAYS. */
export const MAX_MOVES = 5;
const MOVE_DAYS = 30;
/** A backup nobody used for this long is deleted. */
export const KEEP_DAYS = 730;
/** About 30,000 answers, compressed. */
export const MAX_DATA = 200_000;
export const MAX_SAVE_BYTES = MAX_DATA + 4096;
/** New backups per IP address and hour, and of everyone in a day. */
const NEW_PER_IP = 10;
const NEW_PER_DAY = 2000;

const ID = /^[0-9a-f]{32}$/;
const KEY = /^[0-9a-f]{64}$/;
/** No 0/O, 1/I: 32 signs. */
const CODE = /^[A-HJ-NP-Z2-9]{12}$/;
const DATA = /^[A-Za-z0-9+/]+={0,2}$/;

function field(body, name, pattern) {
  const value = body?.[name];
  if (typeof value !== 'string' || !pattern.test(value)) {
    throw new HttpError(400, 'bad_request');
  }
  return value;
}

const codeHash = (code) => sha256(`kabaca-code:${code}`);
const keyHash = (key) => sha256(`kabaca-backup:${key}`);

/** What the next phone shows before anything moves; the player's word. */
function cleanSummary(raw) {
  const count = (n) =>
    Number.isInteger(n) && n >= 0 && n <= 1_000_000 ? n : 0;
  const name = typeof raw?.name === 'string' ? raw.name.slice(0, 40) : null;
  return {
    name,
    streak: count(raw?.streak),
    days: count(raw?.days),
    badges: count(raw?.badges),
  };
}

const COLUMNS =
  'id, key_hash, code_hash, device_hash, player_id, format, summary, saved_at, moved_at, prev_key_hash, prev_code_hash';

const byId = (db, id) =>
  db.prepare(`SELECT ${COLUMNS} FROM backups WHERE id = ?`).bind(id).first();

const canUndo = (row, hash, now) =>
  row.prev_key_hash === hash && now - row.moved_at < UNDO_DAYS * DAY_MS;

/** The backup whose key the phone holds; throws `no_backup` or `moved`. */
async function owned(db, proof, now) {
  const id = field(proof, 'id', ID);
  const hash = await keyHash(field(proof, 'key', KEY));
  const row = await byId(db, id);
  if (!row) throw new HttpError(404, 'no_backup');
  if (row.key_hash !== hash) {
    throw new HttpError(409, 'moved', { can_undo: canUndo(row, hash, now) });
  }
  return row;
}

/**
 * Keeps the progress: {id, key, code, format, data, summary}. The first
 * time it makes the backup; a changed code replaces the old one.
 */
export async function save(db, body, { device, player, ipHash }, now) {
  const id = field(body, 'id', ID);
  const key = await keyHash(field(body, 'key', KEY));
  const code = await codeHash(field(body, 'code', CODE));
  const data = body.data;
  if (typeof data !== 'string' || data.length > MAX_DATA) {
    throw new HttpError(413, 'too_large');
  }
  if (!DATA.test(data) || !Number.isInteger(body.format) || body.format < 1) {
    throw new HttpError(400, 'bad_request');
  }
  const summary = JSON.stringify(cleanSummary(body.summary));
  if (await byId(db, id)) {
    await owned(db, body, now);
  } else {
    await limitNew(db, ipHash, now);
  }
  try {
    // The key is checked again in the write: the progress may just have
    // gone to another phone.
    const row = await db
      .prepare(
        `INSERT INTO backups (id, key_hash, code_hash, device_hash, player_id, format, summary, data, created_at, saved_at, seen_at)
           VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?9, ?9)
         ON CONFLICT (id) DO UPDATE SET code_hash = excluded.code_hash,
           device_hash = COALESCE(excluded.device_hash, device_hash),
           player_id = excluded.player_id, format = excluded.format,
           summary = excluded.summary, data = excluded.data,
           saved_at = excluded.saved_at, seen_at = excluded.seen_at
           WHERE key_hash = excluded.key_hash
         RETURNING id`,
      )
      .bind(id, key, code, device, player?.id ?? null, body.format, summary, data, now)
      .first();
    if (!row) throw new HttpError(409, 'moved', { can_undo: false });
  } catch (e) {
    if (String(e).includes('UNIQUE')) throw new HttpError(409, 'code_taken');
    throw e;
  }
  return { saved_at: now };
}

async function limitNew(db, ipHash, now) {
  const { mine, all } = await db
    .prepare(
      `SELECT COUNT(CASE WHEN ip_hash = ?1 AND at >= ?2 THEN 1 END) AS mine,
              COUNT(*) AS "all" FROM backup_new WHERE at >= ?3`,
    )
    .bind(ipHash, now - DAY_MS / 24, now - DAY_MS)
    .first();
  if (mine >= NEW_PER_IP || all >= NEW_PER_DAY) {
    throw new HttpError(429, 'rate_limited');
  }
  await db
    .prepare('INSERT INTO backup_new (ip_hash, at) VALUES (?, ?)')
    .bind(ipHash, now)
    .run();
}

/**
 * Asked when the app opens: whether the phone still holds the progress.
 * `elsewhere` tells that it lives on another phone, and this one only has
 * a copy (the phone's own backup brought it along).
 */
export async function status(db, body, { device, player }, now) {
  let elsewhere =
    device !== null && !!player?.device_hash && player.device_hash !== device;
  if (!body.backup) return { backup: null, elsewhere };
  let row;
  try {
    row = await owned(db, body.backup, now);
  } catch (e) {
    if (!(e instanceof HttpError) || e.status === 400) throw e;
    return e.code === 'moved'
      ? { backup: 'moved', elsewhere: false, ...e.extra }
      : { backup: 'gone', elsewhere };
  }
  if (device !== null && row.device_hash && row.device_hash !== device) {
    elsewhere = true;
  }
  await db
    .prepare('UPDATE backups SET seen_at = ?1 WHERE id = ?2 AND seen_at < ?3')
    .bind(now, row.id, now - DAY_MS)
    .run();
  return { backup: 'ok', elsewhere, saved_at: row.saved_at };
}

/**
 * The backup meant by [from]: {code}, {backup: {id, key}} (a copy brought
 * along by the phone's own backup) or {device: true} (the app was
 * reinstalled on the phone the progress lives on).
 */
async function find(db, from, device, now) {
  if (from?.code !== undefined) {
    const hash = await codeHash(field(from, 'code', CODE));
    const row = await db
      .prepare(`SELECT ${COLUMNS} FROM backups WHERE code_hash = ?`)
      .bind(hash)
      .first();
    if (row) return row;
    const used = await db
      .prepare('SELECT 1 AS x FROM backups WHERE prev_code_hash = ?')
      .bind(hash)
      .first();
    throw new HttpError(404, used ? 'code_used' : 'no_backup');
  }
  if (from?.backup) return owned(db, from.backup, now);
  if (from?.device === true && device !== null) {
    const row = await db
      .prepare(
        `SELECT ${COLUMNS} FROM backups WHERE device_hash = ? ORDER BY saved_at DESC LIMIT 1`,
      )
      .bind(device)
      .first();
    if (row) return row;
    throw new HttpError(404, 'no_backup');
  }
  throw new HttpError(400, 'bad_request');
}

const nicknameOf = async (db, id) =>
  id === null
    ? null
    : ((
        await db
          .prepare('SELECT nickname FROM players WHERE id = ?')
          .bind(id)
          .first()
      )?.nickname ?? null);

/** A look before the move: nothing changes. */
export async function peek(db, body, { device }, now) {
  const row = await find(db, body.from, device, now);
  return {
    format: row.format,
    saved_at: row.saved_at,
    summary: JSON.parse(row.summary),
    account: await nicknameOf(db, row.player_id),
  };
}

/** The fresh secrets a phone made for the progress it takes over. */
async function fresh(body) {
  return {
    key: await keyHash(field(body, 'key', KEY)),
    code: await codeHash(field(body, 'code', CODE)),
  };
}

/**
 * Brings the progress to this phone: {from, key, code, format}, with a new
 * key and code. Repeating it after a lost answer gives the same again.
 */
export async function claim(db, body, context, now) {
  const { device } = context;
  const next = await fresh(body);
  const done = await db
    .prepare(`SELECT ${COLUMNS} FROM backups WHERE key_hash = ? AND code_hash = ?`)
    .bind(next.key, next.code)
    .first();
  if (done) return handOver(db, done, context, now);

  const row = await find(db, body.from, device, now);
  // An app that cannot read the data must not take it from the one that can.
  if (!(body.format >= row.format)) throw new HttpError(409, 'update_app');
  const same = device !== null && row.device_hash === device;
  if (!same) {
    const { n } = await db
      .prepare('SELECT COUNT(*) AS n FROM backup_moves WHERE backup_id = ? AND at >= ?')
      .bind(row.id, now - MOVE_DAYS * DAY_MS)
      .first();
    if (n >= MAX_MOVES) throw new HttpError(429, 'move_limit');
  }
  // Two phones with the same code: the key decides who was first. A
  // reinstall on the same phone leaves nobody behind to take it back.
  const moved = await db
    .prepare(
      `UPDATE backups SET key_hash = ?1, code_hash = ?2, device_hash = ?3,
         prev_key_hash = CASE WHEN ?4 THEN NULL ELSE key_hash END,
         prev_code_hash = code_hash, moved_at = ?5, seen_at = ?5
        WHERE id = ?6 AND key_hash = ?7 RETURNING ${COLUMNS}`,
    )
    .bind(next.key, next.code, device, same ? 1 : 0, now, row.id, row.key_hash)
    .first();
  if (!moved) throw new HttpError(404, 'code_used');
  if (!same) {
    await db
      .prepare('INSERT INTO backup_moves (backup_id, at) VALUES (?, ?)')
      .bind(row.id, now)
      .run();
  }
  return handOver(db, moved, { ...context, from: row.device_hash }, now);
}

/** "Bunu ben yapmadım, geri al": {backup: {id, key}, key, code}. */
export async function undo(db, body, context, now) {
  const next = await fresh(body);
  const id = field(body.backup, 'id', ID);
  const old = await keyHash(field(body.backup, 'key', KEY));
  const row = await byId(db, id);
  if (!row) throw new HttpError(404, 'no_backup');
  if (row.key_hash === next.key) return handOver(db, row, context, now);
  if (!canUndo(row, old, now)) throw new HttpError(409, 'undo_over');
  const back = await db
    .prepare(
      `UPDATE backups SET key_hash = ?1, code_hash = ?2, device_hash = ?3,
         prev_key_hash = NULL, prev_code_hash = code_hash, moved_at = ?4, seen_at = ?4
        WHERE id = ?5 AND prev_key_hash = ?6 RETURNING ${COLUMNS}`,
    )
    .bind(next.key, next.code, context.device, now, id, old)
    .first();
  if (!back) throw new HttpError(409, 'undo_over');
  return handOver(db, back, { ...context, from: row.device_hash }, now);
}

/** The answer of a move: the data, and the account with a new token. */
async function handOver(db, row, context, now) {
  const { data } = await db
    .prepare('SELECT data FROM backups WHERE id = ?')
    .bind(row.id)
    .first();
  const own = context.ownBackup;
  if (own && own.id !== row.id) {
    await db
      .prepare('DELETE FROM backups WHERE id = ? AND key_hash = ?')
      .bind(field(own, 'id', ID), await keyHash(field(own, 'key', KEY)))
      .run();
  }
  const account =
    row.player_id === null
      ? null
      : await moveAccount(db, row.player_id, context, now);
  return {
    id: row.id,
    format: row.format,
    saved_at: row.saved_at,
    data,
    account,
  };
}

/**
 * Ties account [id] to this phone with a new token, so the phone it was on
 * is signed out. Another account of this phone ends, as when leaving.
 * Null when the account is gone.
 */
export async function moveAccount(
  db,
  id,
  { device, player, from = null, remove },
  now,
) {
  const account = await db
    .prepare('SELECT id, nickname, device_hash FROM players WHERE id = ?')
    .bind(id)
    .first();
  if (!account) return null;
  const others = new Map();
  if (device !== null) {
    const { results } = await db
      .prepare('SELECT id, nickname FROM players WHERE device_hash = ? AND id <> ?')
      .bind(device, id)
      .all();
    for (const p of results) others.set(p.id, p);
  }
  if (player && player.id !== id) others.set(player.id, player);

  const token = randomToken();
  const statements = [...others.values()].flatMap((p) => remove(db, p));
  statements.push(
    db
      .prepare('UPDATE players SET token_hash = ?, device_hash = ? WHERE id = ?')
      .bind(await sha256(token), device, id),
  );
  const old = from ?? account.device_hash;
  if (device !== null && old !== device) {
    // A day stays one score, whichever phone or account sent it: what the
    // old phone sent counts here too. A day only the account that just
    // ended had sent goes free, so the app can send it for this one.
    if (others.size > 0) {
      statements.push(
        db
          .prepare(
            `DELETE FROM device_days WHERE device_hash = ?1
               AND day NOT IN (SELECT day FROM scores WHERE player_id = ?2)`,
          )
          .bind(device, id),
      );
    }
    statements.push(
      db
        .prepare(
          `INSERT OR IGNORE INTO device_days (device_hash, day)
             SELECT ?1, day FROM device_days WHERE device_hash = ?2
             UNION SELECT ?1, day FROM scores WHERE player_id = ?3 AND day >= ?4`,
        )
        .bind(device, old, id, turkeyDayIndex(now) - 1),
    );
  }
  await db.batch(statements);
  return { id, token, nickname: account.nickname };
}

/** "Yedeği sil": gone at once, the code with it. */
export async function erase(db, body, now) {
  const row = await owned(db, body, now);
  await db.batch([
    db.prepare('DELETE FROM backups WHERE id = ?').bind(row.id),
    db.prepare('DELETE FROM backup_moves WHERE backup_id = ?').bind(row.id),
  ]);
  return { deleted: true };
}

export async function cleanUp(db, now) {
  await db.batch([
    db.prepare('DELETE FROM backup_new WHERE at < ?').bind(now - DAY_MS),
    db
      .prepare('DELETE FROM backup_moves WHERE at < ?')
      .bind(now - MOVE_DAYS * DAY_MS),
    db
      .prepare('DELETE FROM backups WHERE seen_at < ?')
      .bind(now - KEEP_DAYS * DAY_MS),
    db
      .prepare(
        'UPDATE backups SET prev_key_hash = NULL, prev_code_hash = NULL WHERE moved_at < ? AND prev_code_hash IS NOT NULL',
      )
      .bind(now - UNDO_DAYS * DAY_MS),
  ]);
}
