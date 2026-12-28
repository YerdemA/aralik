import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';

import { createD1 } from './d1.js';
import { handle } from '../src/index.js';

const NOW = Date.UTC(2026, 11, 28, 12);
const STATS = {
  days: 20, longest_streak: 12, average: 310, best: 455, answered: 140, hits: 118,
  duels: 30, duels_won: 17, tournaments_won: 2,
};
const LOOK = '011100000';

function world() {
  const db = createD1();
  const call = async (method, path, body) => {
    const r = await handle(
      new Request(`https://lb.example${path}`, { method, body: body && JSON.stringify(body) }),
      { DB: db },
      NOW,
    );
    return { status: r.status, body: await r.json() };
  };
  return {
    db,
    join: (id, nickname) =>
      db.raw
        .prepare(
          'INSERT INTO players (id, token_hash, nickname, nickname_key, created_at) VALUES (?, ?, ?, ?, 0)',
        )
        .run(id, createHash('sha256').update('t').digest('hex'), nickname, nickname.toLowerCase()),
    send: (id, body) => call('POST', '/v1/profile', { id, token: 't', ...body }),
    see: (name) => call('GET', `/v1/profile?name=${encodeURIComponent(name)}`),
    call,
  };
}

const full = { look: LOOK, badges: ['streak_3', 'first_day'], stats: STATS };

test('a profile shows what the app sent and the server knows', async () => {
  const w = world();
  w.join('a', 'Kaplan');
  w.db.raw.prepare("INSERT INTO year_awards VALUES (2026, 'wolf', 'a', 9, NULL)").run();
  w.db.raw
    .prepare("INSERT INTO scores (day, player_id, points, hits, submitted_at) VALUES (3, 'a', 200, 3, 1)")
    .run();
  assert.deepEqual((await w.send('a', full)).body, { hidden: false });
  const { status, body } = await w.see('kaplan');
  assert.equal(status, 200);
  assert.deepEqual(body, {
    nickname: 'Kaplan',
    look: LOOK,
    hidden: false,
    medals: [{ kind: 'wolf', year: 2026 }],
    firsts: 1,
    badges: full.badges,
    stats: STATS,
  });
});

test('a player with an older app: medals and mascot, no badges yet', async () => {
  const w = world();
  w.join('a', 'Kaplan');
  w.db.raw
    .prepare("INSERT INTO scores (day, player_id, points, hits, submitted_at, look) VALUES (3, 'a', 200, 3, 1, ?)")
    .run(LOOK);
  const { body } = await w.see('Kaplan');
  assert.equal(body.look, LOOK);
  assert.equal(body.badges, null);
  assert.equal(body.stats, null);
});

test('hiding shows the name and mascot only and deletes the rest', async () => {
  const w = world();
  w.join('a', 'Kaplan');
  w.db.raw.prepare("INSERT INTO year_awards VALUES (2026, 'wolf', 'a', 9, NULL)").run();
  await w.send('a', full);
  assert.deepEqual((await w.send('a', { look: LOOK, hidden: true })).body, { hidden: true });
  assert.deepEqual((await w.see('Kaplan')).body, { nickname: 'Kaplan', look: LOOK, hidden: true });
  const row = () => w.db.raw.prepare('SELECT hidden, badges, stats FROM profiles').get();
  assert.deepEqual({ ...row() }, { hidden: 1, badges: null, stats: null });

  // An app that forgot the choice (reinstalled) does not undo it.
  assert.deepEqual((await w.send('a', full)).body, { hidden: true });
  assert.deepEqual({ ...row() }, { hidden: 1, badges: null, stats: null });

  assert.deepEqual((await w.send('a', { ...full, hidden: false })).body, { hidden: false });
  assert.deepEqual((await w.see('Kaplan')).body.stats, STATS);
});

test('malformed profiles and other accounts are refused', async () => {
  const w = world();
  w.join('a', 'Kaplan');
  for (const bad of [
    {},
    { ...full, badges: ['<b>'] },
    { ...full, badges: 'x' },
    { ...full, stats: { ...STATS, days: 9999 } },
    { ...full, stats: { ...STATS, hits: 141 } },
    { ...full, stats: { ...STATS, best: 501 } },
    { ...full, stats: { ...STATS, average: 1.5 } },
    { ...full, hidden: 'yes' },
  ]) {
    assert.equal((await w.send('a', bad)).status, 400, JSON.stringify(bad));
  }
  assert.equal((await w.send('a', { ...full, token: 'x' })).status, 401);
  assert.equal((await w.send('b', full)).status, 401);
});

test('no profile for a name off the boards, unknown or missing', async () => {
  const w = world();
  w.join('a', 'Kaplan');
  await w.send('a', full);
  w.db.raw.prepare('UPDATE players SET hidden = 1').run();
  assert.equal((await w.see('Kaplan')).status, 404);
  assert.equal((await w.see('Kimse')).status, 404);
  assert.equal((await w.call('GET', '/v1/profile')).status, 404);
});

test('leaving deletes the profile', async () => {
  const w = world();
  w.join('a', 'Kaplan');
  await w.send('a', full);
  assert.equal((await w.call('POST', '/v1/delete', { id: 'a', token: 't' })).status, 200);
  assert.equal(w.db.raw.prepare('SELECT COUNT(*) AS n FROM profiles').get().n, 0);
});
