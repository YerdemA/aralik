import { beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { cleanUp, handle } from '../src/index.js';
import { KEEP_DAYS, MAX_DATA, MAX_MOVES } from '../src/backup.js';
import { createD1 } from './d1.js';

const NOW = Date.UTC(2026, 10, 4, 9); // day 3
const DAY = 24 * 60 * 60 * 1000;
const OLD = 'a'.repeat(64);
const NEW = 'b'.repeat(64);
const THIRD = 'c'.repeat(64);
const id = (n) => String(n).padStart(32, '0');
const key = (n) => String(n).padStart(64, '0');
const code = (c) => c.repeat(12);

let env;
beforeEach(() => {
  env = { DB: createD1() };
});

async function call(path, body, { now = NOW, ip = '1.2.3.4' } = {}) {
  const r = await handle(
    new Request(`https://lb.example/v1/${path}`, {
      method: 'POST',
      headers: { 'cf-connecting-ip': ip },
      body: JSON.stringify(body),
    }),
    env,
    now,
  );
  return { status: r.status, body: await r.json() };
}

const row = (sql, ...p) => env.DB.raw.prepare(sql).get(...p);
const play = (player, day = 3, points = 400) =>
  env.DB.raw
    .prepare('INSERT INTO scores (day, player_id, points, hits, submitted_at) VALUES (?, ?, ?, 4, 1)')
    .run(day, player, points);
const sent = (device, day) =>
  env.DB.raw.prepare('INSERT INTO device_days (device_hash, day) VALUES (?, ?)').run(device, day);

async function join(nickname, device) {
  const r = await call('register', { nickname, device });
  assert.equal(r.status, 201);
  return { id: r.body.id, token: r.body.token };
}

const saving = (over = {}) => ({
  id: id(1),
  key: key(1),
  code: code('A'),
  format: 1,
  data: 'b2xk',
  summary: { name: 'Kaplan', streak: 12, days: 40, badges: 9 },
  device: OLD,
  ...over,
});
const claiming = (over = {}) => ({
  from: { code: code('A') },
  key: key(2),
  code: code('B'),
  format: 1,
  device: NEW,
  ...over,
});
async function ok(path, body, options) {
  const r = await call(path, body, options);
  assert.equal(r.status, 200, JSON.stringify(r.body));
  return r.body;
}

test('only hashes of the key and the code are kept', async () => {
  await ok('backup/save', saving());
  const stored = JSON.stringify(row('SELECT * FROM backups'));
  assert.ok(!stored.includes(key(1)) && !stored.includes(code('A')));
  assert.ok(!stored.includes(OLD));
});

test('a code shows what it brings, and nothing changes', async () => {
  const player = await join('Kaplan', OLD);
  await ok('backup/save', saving({ player }));
  const seen = await ok('backup/peek', { from: { code: code('A') }, device: NEW });
  assert.deepEqual(seen, {
    format: 1,
    saved_at: NOW,
    summary: { name: 'Kaplan', streak: 12, days: 40, badges: 9 },
    account: 'Kaplan',
  });
  const s = await ok('backup/status', { backup: { id: id(1), key: key(1) }, player, device: OLD });
  assert.deepEqual(s, { backup: 'ok', elsewhere: false, saved_at: NOW });
});

test('the move takes the account along and closes the old phone', async () => {
  const player = await join('Kaplan', OLD);
  play(player.id);
  await ok('backup/save', saving({ player }));
  const got = await ok('backup/claim', claiming());
  assert.equal(got.data, 'b2xk');
  assert.equal(got.account.id, player.id);
  assert.equal(got.account.nickname, 'Kaplan');
  const old = await ok('backup/status', { backup: { id: id(1), key: key(1) }, player, device: OLD });
  assert.deepEqual(old, { backup: 'moved', elsewhere: false, can_undo: true });
  const late = await call('backup/save', saving({ data: 'bGF0ZQ==' }));
  assert.deepEqual(late, { status: 409, body: { error: 'moved', can_undo: true } });
  // Signed out there, and that phone's key gives nothing back either.
  assert.equal((await call('profile', { ...player, hidden: true })).status, 401);
  assert.equal((await ok('device', { device: OLD })).account, null);
  assert.equal((await ok('device', { device: NEW })).account.id, player.id);
  assert.equal(row('SELECT COUNT(*) AS n FROM scores').n, 1);
});

test('a lost answer: asking again gives the same progress', async () => {
  const player = await join('Kaplan', OLD);
  await ok('backup/save', saving({ player }));
  await ok('backup/claim', claiming());
  const again = await ok('backup/claim', claiming());
  assert.equal(again.data, 'b2xk');
  assert.equal(again.account.id, player.id);
  assert.equal(row('SELECT COUNT(*) AS n FROM backup_moves').n, 1);
  // The token of the second answer is the one that works.
  await ok('profile', { id: player.id, token: again.account.token, hidden: true });
});

test('a code works once; the new one is the new phone\'s', async () => {
  await ok('backup/save', saving());
  await ok('backup/claim', claiming());
  const second = await call('backup/claim', claiming({ key: key(3), code: code('C'), device: THIRD }));
  assert.deepEqual(second, { status: 404, body: { error: 'code_used' } });
  const wrong = await call('backup/peek', { from: { code: code('Z') }, device: THIRD });
  assert.deepEqual(wrong, { status: 404, body: { error: 'no_backup' } });
  await ok('backup/peek', { from: { code: code('B') }, device: THIRD });
});

test('the old phone can take it back for seven days, once', async () => {
  const player = await join('Kaplan', OLD);
  await ok('backup/save', saving({ player }));
  await ok('backup/claim', claiming());
  const undoing = { backup: { id: id(1), key: key(1) }, key: key(4), code: code('D'), device: OLD };
  const late = await call('backup/undo', undoing, { now: NOW + 7 * DAY });
  assert.deepEqual(late, { status: 409, body: { error: 'undo_over' } });
  const back = await ok('backup/undo', undoing, { now: NOW + 6 * DAY });
  assert.equal(back.account.id, player.id);
  await ok('backup/undo', undoing, { now: NOW + 6 * DAY }); // a lost answer
  // Whoever had taken it is out, cannot undo in turn, and the code they
  // were given is dead.
  const thief = await ok('backup/status', { backup: { id: id(1), key: key(2) }, device: NEW });
  assert.deepEqual(thief, { backup: 'moved', elsewhere: false, can_undo: false });
  assert.equal((await call('backup/undo', { ...undoing, backup: { id: id(1), key: key(2) }, key: key(5), code: code('E'), device: NEW })).status, 409);
  assert.equal((await call('backup/peek', { from: { code: code('B') } })).status, 404);
});

test('the account opened on the new phone ends, its day can be sent again', async () => {
  const player = await join('Kaplan', OLD);
  await ok('backup/save', saving({ player }));
  const other = await join('Yeniad', NEW);
  await ok('backup/save', saving({ id: id(2), key: key(9), code: code('K'), device: NEW, player: other }));
  play(other.id);
  const hash = row('SELECT device_hash AS h FROM players WHERE id = ?', other.id).h;
  sent(hash, 3);
  await ok('backup/claim', claiming({ player: other, own: { id: id(2), key: key(9) } }));
  assert.equal(row('SELECT COUNT(*) AS n FROM players').n, 1);
  assert.equal(row('SELECT COUNT(*) AS n FROM scores').n, 0);
  assert.equal(row('SELECT COUNT(*) AS n FROM backups').n, 1);
  assert.deepEqual((await ok('device', { device: NEW })).days, []);
});

test('a day the old phone sent is sent for the new one too', async () => {
  const player = await join('Kaplan', OLD);
  await ok('backup/save', saving({ player }));
  play(player.id);
  sent(row('SELECT device_hash AS h FROM players').h, 3);
  await join('Yeniad', NEW);
  await ok('backup/claim', claiming());
  assert.deepEqual((await ok('device', { device: NEW })).days, [3]);
  assert.deepEqual((await ok('device', { device: OLD })).days, [3]);
});

test('without an account in the backup the new phone keeps its own', async () => {
  await ok('backup/save', saving());
  const own = await join('Yeniad', NEW);
  assert.equal((await ok('backup/claim', claiming({ player: own }))).account, null);
  await ok('profile', { ...own, hidden: true });
});

test('a reinstalled app finds its progress by the phone, not counted as a move', async () => {
  const player = await join('Kaplan', OLD);
  await ok('backup/save', saving({ player }));
  assert.equal((await call('backup/peek', { from: { device: true }, device: NEW })).status, 404);
  await ok('backup/peek', { from: { device: true }, device: OLD });
  const got = await ok('backup/claim', claiming({ from: { device: true }, device: OLD }));
  assert.equal(got.account.id, player.id);
  assert.equal(row('SELECT COUNT(*) AS n FROM backup_moves').n, 0);
  assert.equal(row('SELECT prev_key_hash AS p FROM backups').p, null);
});

test('a copy on a second phone is noticed and can be made the real one', async () => {
  const player = await join('Kaplan', OLD);
  await ok('backup/save', saving({ player }));
  const proof = { id: id(1), key: key(1) };
  const s = await ok('backup/status', { backup: proof, player, device: NEW });
  assert.equal(s.elsewhere, true);
  await ok('backup/claim', claiming({ from: { backup: proof }, player }));
  assert.equal((await ok('backup/status', { backup: proof, device: OLD })).backup, 'moved');
});

test('a copied account without a backup is noticed and moves alone', async () => {
  const player = await join('Kaplan', OLD);
  assert.equal((await ok('backup/status', { player, device: NEW })).elsewhere, true);
  const { account } = await ok('backup/account', { player, device: NEW });
  assert.equal((await ok('backup/status', { player: account, device: NEW })).elsewhere, false);
  assert.equal((await call('backup/account', { player, device: OLD })).status, 401);
});

test('an older app cannot take progress it cannot read', async () => {
  await ok('backup/save', saving({ format: 2 }));
  const r = await call('backup/claim', claiming());
  assert.deepEqual(r, { status: 409, body: { error: 'update_app' } });
  assert.equal((await ok('backup/status', { backup: { id: id(1), key: key(1) }, device: OLD })).backup, 'ok');
});

test('moves are limited', async () => {
  await ok('backup/save', saving());
  const letters = 'ABCDEFGH';
  const step = (n) =>
    call('backup/claim', claiming({
      from: { code: code(letters[n]) },
      key: key(10 + n),
      code: code(letters[n + 1]),
      device: n % 2 ? OLD : NEW,
    }));
  for (let n = 0; n < MAX_MOVES; n++) assert.equal((await step(n)).status, 200);
  assert.deepEqual(await step(MAX_MOVES), { status: 429, body: { error: 'move_limit' } });
});

test('leaving the leaderboard keeps the backup; deleting it ends the code', async () => {
  const player = await join('Kaplan', OLD);
  await ok('backup/save', saving({ player }));
  await ok('delete', player);
  assert.equal((await ok('backup/peek', { from: { code: code('A') } })).account, null);
  await ok('backup/delete', { id: id(1), key: key(1) });
  assert.equal((await call('backup/peek', { from: { code: code('A') } })).status, 404);
  assert.equal((await ok('backup/status', { backup: { id: id(1), key: key(1) }, device: OLD })).backup, 'gone');
});

test('a changed code replaces the old one; another\'s code is refused', async () => {
  await ok('backup/save', saving());
  await ok('backup/save', saving({ code: code('C') }));
  assert.equal((await call('backup/peek', { from: { code: code('A') } })).status, 404);
  const taken = await call('backup/save', saving({ id: id(2), key: key(2), code: code('C') }));
  assert.deepEqual(taken, { status: 409, body: { error: 'code_taken' } });
});

test('malformed, oversized and too many new backups are refused', async () => {
  for (const bad of [{ id: 'x' }, { key: '1' }, { code: 'ABC' }, { data: '<>' }, { format: 0 }]) {
    assert.equal((await call('backup/save', saving(bad))).status, 400);
  }
  assert.equal((await call('backup/save', saving({ data: 'A'.repeat(MAX_DATA + 4) }))).status, 413);
  assert.equal((await call('backup/claim', claiming({ from: {} }))).status, 400);
  assert.equal((await call('backup/nope', {})).status, 404);
  const signs = 'ABCDEFGHJKL';
  let last;
  for (let n = 0; n < signs.length; n++) {
    last = await call('backup/save', saving({ id: id(n + 20), code: code(signs[n]) }));
  }
  assert.deepEqual(last, { status: 429, body: { error: 'rate_limited' } });
});

test('unused backups go after 24 months, a used one stays', async () => {
  await ok('backup/save', saving());
  const later = NOW + (KEEP_DAYS - 1) * DAY;
  await ok('backup/status', { backup: { id: id(1), key: key(1) }, device: OLD }, { now: later });
  await cleanUp(env, later + 2 * DAY);
  assert.equal(row('SELECT COUNT(*) AS n FROM backups').n, 1);
  await cleanUp(env, later + (KEEP_DAYS + 1) * DAY);
  assert.equal(row('SELECT COUNT(*) AS n FROM backups').n, 0);
});
