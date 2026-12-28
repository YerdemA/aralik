import { test } from 'node:test';
import assert from 'node:assert/strict';

import { createD1 } from './d1.js';
import { cleanUp, handle } from '../src/index.js';
import * as awards from '../src/awards.js';
import { dayIndexOf, turkeyDayIndex } from '../src/days.js';

// The clean-up of 1 January 2027, 03:00 in Turkey.
const NEW_YEAR = Date.UTC(2027, 0, 1);

function world() {
  const db = createD1();
  const player = db.raw.prepare(
    "INSERT INTO players (id, token_hash, nickname, nickname_key, created_at, hidden) VALUES (?, 'x', ?, ?, 0, ?)",
  );
  const score = db.raw.prepare(
    'INSERT INTO scores (day, player_id, points, hits, submitted_at, suspect, look) VALUES (?, ?, ?, ?, ?, ?, ?)',
  );
  const duels = db.raw.prepare(
    'INSERT INTO duel_ratings (month, mode, player_id, rating, played, won, drawn, points, hits, answered, look, updated_at) VALUES (?, ?, ?, 0, ?, ?, 0, 0, 0, 0, ?, 1)',
  );
  return {
    db,
    join: (id, hidden = 0) => player.run(id, id.toUpperCase(), id, hidden),
    bot: (id) => {
      player.run(id, id.toUpperCase(), id, 0);
      db.raw
        .prepare("INSERT INTO bots VALUES (?, ?, '000000000', '{}', 0, 0)")
        .run(id, id);
    },
    score: (day, id, points, hits, { at = 1, suspect = 0, look = null } = {}) =>
      score.run(day, id, points, hits, at, suspect, look),
    duels: (month, id, played, won, mode = 'bank', look = null) =>
      duels.run(month, mode, id, played, won, look),
    get: async (path) => {
      const r = await handle(new Request(`https://lb.example${path}`), { DB: db }, NEW_YEAR);
      return { status: r.status, body: await r.json() };
    },
  };
}

const kinds = (list) => Object.fromEntries(list.map((w) => [w.kind, w.nickname]));

test('the days of a year', () => {
  assert.equal(dayIndexOf(2026, 11, 1), 0);
  assert.equal(dayIndexOf(2027, 1, 1), turkeyDayIndex(NEW_YEAR));
  assert.deepEqual(awards.daysOf(2026), { from: 0, to: 60, days: 61 });
  assert.deepEqual(awards.daysOf(2027), { from: 61, to: 425, days: 365 });
});

test('the clean-up of 1 January settles the year before the old duels go', async () => {
  const w = world();
  w.join('a');
  w.join('b');
  w.join('hid', 1);
  w.bot('bot');
  // November counts too: it is deleted by the same clean-up.
  w.duels(202611, 'a', 30, 20);
  w.duels(202612, 'a', 10, 2, 'math', '111111111');
  w.duels(202612, 'b', 31, 21);
  w.duels(202612, 'bot', 90, 80);
  w.duels(202612, 'hid', 90, 85);
  w.duels(202701, 'b', 50, 50); // the new year
  for (let day = 0; day < 21; day++) {
    w.score(day, 'a', 100, 2);
    w.score(day, 'b', day === 3 ? 480 : 90, 3, { suspect: day === 3 ? 1 : 0, look: '011100000' });
    w.score(day, 'hid', 500, 5);
  }
  w.score(61, 'b', 460, 5); // 1 January 2027
  await cleanUp({ DB: w.db }, NEW_YEAR);

  const { body } = await w.get('/v1/awards?player=a');
  assert.equal(body.year, 2026);
  assert.deepEqual(body.years, [2026]);
  assert.deepEqual(kinds(body.winners), {
    gladiator: 'A', // 22 with math, against 21
    wolf: 'A',
    sniper: 'B',
    strategist: 'B', // 68 % against 55 %
    mathematician: 'A',
    record: 'A', // b's 480 is still suspect
    treasurer: 'B',
    marathon: 'B', // equal days: more points
  });
  const by = Object.fromEntries(body.winners.map((x) => [x.kind, x]));
  assert.deepEqual(by.gladiator, {
    kind: 'gladiator', nickname: 'A', value: 22, times: 1, look: '111111111', me: true,
  });
  assert.equal(by.wolf.value, 20);
  assert.equal(by.sniper.value, 60);
  assert.equal(by.strategist.value, 68);
  assert.equal(by.record.value, 100);
  assert.equal(by.sniper.look, '011100000');
  assert.deepEqual(body.mine.map((m) => m.kind), ['gladiator', 'wolf', 'mathematician', 'record']);

  const months = w.db.raw.prepare('SELECT DISTINCT month FROM duel_ratings ORDER BY month').all();
  assert.deepEqual(months.map((m) => m.month), [202612, 202701]);
});

test('settled once: later changes do not move the medals', async () => {
  const w = world();
  w.join('a');
  w.join('b');
  w.score(5, 'a', 100, 2);
  assert.equal(await awards.settle(w.db, NEW_YEAR), 2026);
  w.score(6, 'b', 400, 5);
  w.score(7, 'b', 400, 5);
  assert.equal(await awards.settle(w.db, NEW_YEAR + 86400e3), null);
  const { body } = await w.get('/v1/awards');
  assert.deepEqual([...new Set(body.winners.map((x) => x.nickname))], ['A']);
  assert.deepEqual(body.mine, []);
});

test('awards nobody qualifies for are not given', async () => {
  const w = world();
  w.join('a');
  w.score(5, 'a', -100, 0);
  w.duels(202612, 'a', 29, 0);
  await awards.settle(w.db, NEW_YEAR);
  const { body } = await w.get('/v1/awards');
  assert.deepEqual(body.winners.map((x) => x.kind), ['wolf', 'marathon']);
});

test('nothing before the first year, and nothing settled yet', async () => {
  const w = world();
  w.join('a');
  w.duels(202611, 'a', 3, 1);
  // Still 2026: 2025 is not a year of the game, and November stays.
  await cleanUp({ DB: w.db }, Date.UTC(2026, 11, 29));
  assert.equal(w.db.raw.prepare('SELECT COUNT(*) AS n FROM award_years').get().n, 0);
  assert.equal(w.db.raw.prepare('SELECT COUNT(*) AS n FROM duel_ratings').get().n, 1);
  assert.deepEqual((await w.get('/v1/awards')).body, { year: null, years: [], winners: [], mine: [] });
  assert.equal((await w.get('/v1/awards?year=x')).status, 400);
});

test('through a year its duels are kept', async () => {
  const w = world();
  w.join('a');
  for (const month of [202611, 202612, 202701, 202702, 202705]) w.duels(month, 'a', 1, 1);
  await cleanUp({ DB: w.db }, Date.UTC(2027, 4, 10));
  const months = w.db.raw.prepare('SELECT month FROM duel_ratings ORDER BY month').all();
  assert.deepEqual(months.map((m) => m.month), [202701, 202702, 202705]);
});

test('a second win counts up; hidden winners are left out, deleted ones gone', async () => {
  const w = world();
  w.join('a');
  w.join('b');
  const give = w.db.raw.prepare('INSERT INTO year_awards VALUES (?, ?, ?, 5, NULL)');
  give.run(2026, 'wolf', 'a');
  give.run(2027, 'wolf', 'a');
  give.run(2027, 'record', 'b');
  const last = (await w.get('/v1/awards?player=a')).body;
  assert.deepEqual(last.years, [2027, 2026]);
  assert.deepEqual(last.winners.map((x) => [x.kind, x.times]), [['wolf', 2], ['record', 1]]);
  assert.deepEqual(last.mine.map((m) => m.year), [2026, 2027]);
  const first = (await w.get('/v1/awards?year=2026')).body;
  assert.deepEqual(first.winners.map((x) => x.times), [1]);
  w.db.raw.prepare("UPDATE players SET hidden = 1 WHERE id = 'b'").run();
  assert.deepEqual((await w.get('/v1/awards')).body.winners.map((x) => x.kind), ['wolf']);
});

test('leaving the leaderboard takes the medals too', async () => {
  const w = world();
  const r = await handle(
    new Request('https://lb.example/v1/register', {
      method: 'POST',
      body: JSON.stringify({ nickname: 'Pars' }),
    }),
    { DB: w.db },
    NEW_YEAR,
  );
  const { id, token } = await r.json();
  w.db.raw.prepare("INSERT INTO year_awards VALUES (2026, 'wolf', ?, 5, NULL)").run(id);
  await handle(
    new Request('https://lb.example/v1/delete', { method: 'POST', body: JSON.stringify({ id, token }) }),
    { DB: w.db },
    NEW_YEAR,
  );
  assert.deepEqual((await w.get('/v1/awards')).body.winners, []);
});

test('days finished first: closed days only, as the board ranks them', async () => {
  const w = world();
  w.join('a');
  w.join('b');
  w.join('hid', 1);
  const today = turkeyDayIndex(NEW_YEAR);
  w.score(1, 'a', 300, 3); // alone
  w.score(2, 'a', 300, 3, { at: 5 });
  w.score(2, 'b', 300, 3, { at: 4 }); // the same points, but earlier
  w.score(3, 'a', 200, 3);
  w.score(3, 'hid', 400, 3); // not on the board
  w.score(4, 'a', 200, 3);
  w.score(4, 'b', 201, 3);
  w.score(today - 2, 'a', 200, 3);
  w.score(today - 1, 'a', 200, 3); // scores may still come
  w.score(today, 'a', 200, 3);
  assert.deepEqual(await w.get('/v1/firsts?player=a'), {
    status: 200,
    body: { firsts: 3 },
  });
  assert.equal((await w.get('/v1/firsts?player=b')).body.firsts, 2);
  assert.equal((await w.get('/v1/firsts?player=nobody')).body.firsts, 0);
  assert.equal((await w.get('/v1/firsts')).status, 400);
});
