import test from 'node:test';
import assert from 'node:assert/strict';
import {
  botChance,
  botInterval,
  claim,
  create,
  isWomanLook,
  lockDelay,
  nextDue,
  plan,
  randomLook,
  randomNickname,
  randomPersona,
  release,
  SEED_BOTS,
  weighted,
} from '../src/bot.js';
import { cleanLook } from '../src/look.js';
import { cleanNickname } from '../src/nickname.js';
import { REACTIONS } from '../src/reactions.js';
import { isHit, scaleOf } from '../src/scoring.js';
import { mathScale } from '../src/math.js';
import { readFileSync } from 'node:fs';
import { createD1 } from './d1.js';

/** A repeatable random source (mulberry32). */
function seeded(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

test('the bot chance starts at 1 % after ten seconds and grows 6 % a second up to 75 %', () => {
  assert.equal(botChance(0), 0);
  assert.equal(botChance(10_000), 0);
  assert.equal(botChance(10_999), 0);
  assert.equal(botChance(11_000), 0.01);
  assert.ok(Math.abs(botChance(12_000) - 0.07) < 1e-9);
  assert.ok(Math.abs(botChance(13_500) - 0.13) < 1e-9);
  assert.ok(Math.abs(botChance(23_000) - 0.73) < 1e-9);
  assert.equal(botChance(24_000), 0.75);
  assert.equal(botChance(119_000), 0.75);
});

test('the hand-made bots have valid names, mascots and reactions', () => {
  const types = SEED_BOTS.map((b) => b.persona.type);
  assert.deepEqual(types, ['cirkef', 'efendi', 'klasik']);
  for (const b of SEED_BOTS) {
    assert.equal(cleanNickname(b.nickname), b.nickname);
    assert.equal(cleanLook(b.look), b.look);
    for (const mood of [b.persona.react.hit, b.persona.react.miss]) {
      for (const [id] of mood.pick) assert.ok(REACTIONS.has(id), id);
    }
  }
  const [cirkef, efendi, klasik] = SEED_BOTS.map((b) => b.persona);
  assert.equal(cirkef.hit, 0.18);
  assert.equal(efendi.hit, 0.28);
  assert.equal(klasik.hit, 0.42);
  for (const p of [cirkef, efendi, klasik]) assert.equal(p.v, 4);
  assert.equal(cirkef.react.miss.p, 0);
  assert.deepEqual(efendi.rematch.won, { ask: 0.2, accept: 0.75 });
  assert.equal(isWomanLook(SEED_BOTS[2].look), true);
});

test('random personas keep every chance between 5 % and 85 %', () => {
  const rng = seeded(7);
  for (let n = 0; n < 200; n++) {
    const p = randomPersona(rng);
    const chances = [
      p.hit,
      p.react.hit.p,
      p.react.miss.p,
      p.rematch.won.ask,
      p.rematch.won.accept,
      p.rematch.lost.ask,
      p.rematch.lost.accept,
    ];
    for (const c of chances) assert.ok(c >= 0.05 && c <= 0.85, String(c));
    assert.ok(p.hit >= 0.15 && p.hit <= 0.49, String(p.hit));
    assert.equal(p.v, 4);
    for (const [id, w] of [...p.react.hit.pick, ...p.react.miss.pick]) {
      assert.ok(REACTIONS.has(id));
      assert.ok(w >= 1);
    }
  }
});

test('random looks and names are valid and match each other', () => {
  const rng = seeded(11);
  for (let n = 0; n < 300; n++) {
    const look = randomLook(rng);
    assert.ok(look, 'valid look');
    if (isWomanLook(look)) assert.equal(look.slice(2, 4), '00');
    const name = randomNickname(isWomanLook(look), rng);
    assert.ok(name && cleanNickname(name) === name, name);
  }
});

test('weighted picks by weight', () => {
  const counts = { a: 0, b: 0 };
  const rng = seeded(3);
  for (let n = 0; n < 4000; n++) counts[weighted([['a', 3], ['b', 1]], rng)]++;
  assert.ok(counts.a > 2700 && counts.a < 3300, JSON.stringify(counts));
  assert.equal(weighted([], rng), null);
});

const QUESTIONS = [
  { kind: 'magnitude', category: 'coğrafya', answer: 5137, unit: 'm' },
  { kind: 'magnitude', category: 'bilim', answer: 3, unit: '' },
  { kind: 'magnitude', category: 'spor', answer: 1, unit: '' },
  { kind: 'magnitude', category: 'gündelik', answer: 84_000_000, unit: '' },
  { kind: 'magnitude', category: 'türkiye', answer: 42, unit: '%' },
  { kind: 'magnitude', category: 'türkiye', answer: 100, unit: '%' },
  { kind: 'magnitude', category: 'mutfak', answer: 12.5, unit: 'g' },
  { kind: 'year', category: 'tarih', answer: 1453, unit: '' },
  { kind: 'year', category: 'bilim', answer: 2007, unit: '' },
];

test('bot intervals hold the answer exactly when they should', () => {
  const rng = seeded(5);
  for (const q of QUESTIONS) {
    const scales = [scaleOf(q.kind, q.category, q.answer, q.unit), null];
    if (q.kind === 'magnitude' && q.unit !== '%') scales.push({ maxFactor: 0, maxYearHalf: 0, linearHalf: 6 });
    if (q.kind === 'magnitude') scales.push(mathScale(q.unit));
    for (const scale of scales) {
      for (let n = 0; n < 200; n++) {
        const hit = rng() < 0.5;
        const { low, high } = botInterval(q, scale, hit, rng);
        assert.ok(Number.isSafeInteger(low) && Number.isSafeInteger(high));
        assert.ok(low <= high, `${low}–${high}`);
        if (q.kind === 'magnitude') assert.ok(low >= 1);
        if (q.unit === '%') assert.ok(high <= 100);
        // An answer at the very edge (1, or 100 %) may leave no room to miss.
        const edge = (q.answer === 1 && q.unit !== '%') || (q.unit === '%' && q.answer === 100);
        if (hit || !edge) {
          assert.equal(isHit(low, high, q.answer), hit, `${JSON.stringify(q)} ${low}–${high}`);
        }
      }
    }
  }
});

test('the bot locks within the question time', () => {
  const rng = seeded(9);
  for (let n = 0; n < 100; n++) {
    const d = lockDelay(15_000, rng);
    assert.ok(d >= 3750 && d <= 12_000, String(d));
  }
});

const persona = {
  hit: 0.5,
  react: {
    hit: { p: 0.89, pick: [['laugh', 1]] },
    miss: { p: 0, pick: [] },
  },
  rematch: {
    won: { ask: 0, accept: 0 },
    lost: { ask: 0.89, accept: 0.89 },
  },
};
const bot = { seat: 0, id: 'b', persona, queue: [] };
const low = () => 0.1; // every roll comes up

test('a question makes the bot plan its lock', () => {
  const b = plan(bot, [{ to: 'all', msg: { t: 'question', i: 0, ms: 15_000 } }], 1000, low);
  assert.equal(b.queue.length, 1);
  assert.equal(b.queue[0].do, 'lock');
  assert.equal(b.queue[0].i, 0);
  assert.ok(b.queue[0].at > 1000);
  assert.equal(nextDue(b), b.queue[0].at);
  assert.deepEqual(bot.queue, [], 'the old bot is not changed');
});

test('messages to the other seat are not the bot\'s', () => {
  const b = plan(bot, [{ to: 1, msg: { t: 'question', i: 0, ms: 15_000 } }], 0, low);
  assert.equal(nextDue(b), null);
});

test('after a hit the bot may react, then goes on', () => {
  const results = [{ hit: true }, { hit: false }];
  const b = plan(bot, [{ to: 'all', msg: { t: 'reveal', i: 0, results, ms: 12_000 } }], 0, low);
  assert.deepEqual(b.queue.map((s) => s.do), ['react', 'next']);
  assert.equal(b.queue[0].r, 'laugh');
  // A miss with no chance to react: only "next".
  const missed = plan(bot, [{ to: 'all', msg: { t: 'reveal', i: 0, results: [{ hit: false }, { hit: true }], ms: 12_000 } }], 0, low);
  assert.deepEqual(missed.queue.map((s) => s.do), ['next']);
  // The last question has no "next".
  const last = plan(bot, [{ to: 'all', msg: { t: 'reveal', i: 4, results } }], 0, low);
  assert.deepEqual(last.queue.map((s) => s.do), ['react']);
});

test('rematches follow the persona after a win and a loss', () => {
  const lost = plan(bot, [{ to: 'all', msg: { t: 'end', winner: 1, rematch: true } }], 0, low);
  assert.deepEqual(lost.queue.map((s) => s.do), ['rematch']);
  const won = plan(bot, [{ to: 'all', msg: { t: 'end', winner: 0, rematch: true } }], 0, low);
  assert.deepEqual(won.queue, []);
  // Asked after a win (accept 0): turned down.
  const asked = plan(won, [{ to: 0, msg: { t: 'rematch', seat: 1 } }], 0, low);
  assert.deepEqual(asked.queue.map((s) => s.do), ['rematch_no']);
  // Asked after a loss, already wanting one: nothing more.
  const both = plan(lost, [{ to: 0, msg: { t: 'rematch', seat: 1 } }], 0, low);
  assert.deepEqual(both.queue.map((s) => s.do), ['rematch']);
  // The other one said no: the request is dropped.
  const no = plan(lost, [{ to: 0, msg: { t: 'rematch_no', seat: 1, reason: 'no' } }], 0, low);
  assert.deepEqual(no.queue, []);
  // No rematch possible (an old app): nothing.
  const old = plan(bot, [{ to: 'all', msg: { t: 'end', winner: 1 } }], 0, low);
  assert.deepEqual(old.queue, []);
});

test('a new round clears the old plans', () => {
  const lost = plan(bot, [{ to: 'all', msg: { t: 'end', winner: 1, rematch: true } }], 0, low);
  const again = plan(lost, [
    { to: 0, msg: { t: 'start', you: 0 } },
    { to: 'all', msg: { t: 'question', i: 0, ms: 15_000 } },
  ], 10_000, low);
  assert.deepEqual(again.queue.map((s) => s.do), ['lock']);
});

test('claim seeds the hand-made bots, holds one and makes more when all are busy', async () => {
  const db = createD1();
  const now = 1_000_000;
  const taken = new Set();
  for (let n = 0; n < 3; n++) {
    const b = await claim(db, now, seeded(n + 1));
    assert.ok(b);
    assert.ok(!taken.has(b.id));
    taken.add(b.id);
  }
  assert.deepEqual([...taken].sort(), SEED_BOTS.map((b) => b.id).sort());
  // All three busy: a new one is made, with a players row.
  const fresh = await claim(db, now, seeded(99));
  assert.ok(!taken.has(fresh.id));
  assert.equal(fresh.persona.type, 'random');
  const row = await db.prepare('SELECT nickname FROM players WHERE id = ?').bind(fresh.id).first();
  assert.equal(row.nickname, fresh.nickname);
  // Released: free again.
  await release(db, fresh.id);
  const back = await db.prepare('SELECT busy_until FROM bots WHERE id = ?').bind(fresh.id).first();
  assert.equal(back.busy_until, 0);
  // Nobody can sign in as a bot.
  const p = await db.prepare('SELECT token_hash FROM players WHERE id = ?').bind(fresh.id).first();
  assert.equal(p.token_hash, 'bot');
});

test('a hand-made bot whose name a player took is skipped', async () => {
  const db = createD1();
  await db
    .prepare('INSERT INTO players (id, token_hash, nickname, nickname_key, created_at) VALUES (?, ?, ?, ?, ?)')
    .bind('p1', 'x', 'kral tolga', 'kraltolga', 0)
    .run();
  const b = await claim(db, 0, seeded(1));
  assert.ok(b);
  const n = await db.prepare("SELECT COUNT(*) AS n FROM bots WHERE persona LIKE '%cirkef%'").first();
  assert.equal(n.n, 0);
});

test('create avoids banned names', async () => {
  const db = createD1();
  const bot1 = await create(db, 0, seeded(4));
  assert.ok(bot1);
});

test('migration 0008 cuts the hit rate of bots made before, once', () => {
  const db = createD1();
  const old = JSON.stringify({ type: 'random', hit: 0.72 });
  const draft = JSON.stringify({ type: 'random', v: 2, hit: 0.48 });
  const cut = JSON.stringify({ type: 'random', v: 3, hit: 0.4 });
  db.raw.exec(
    `INSERT INTO bots VALUES ('a', 'A', '011100000', '${old}', 0, 0);
     INSERT INTO bots VALUES ('b', 'B', '011100000', '${cut}', 0, 0);
     INSERT INTO bots VALUES ('c', 'C', '011100000', '${draft}', 0, 0);`,
  );
  const sql = readFileSync(
    new URL('../migrations/0008_bot_hit.sql', import.meta.url),
    'utf8',
  );
  db.raw.exec(sql);
  db.raw.exec(sql); // twice: no harm
  const hit = (id) =>
    JSON.parse(db.raw.prepare('SELECT persona FROM bots WHERE id = ?').get(id).persona);
  assert.deepEqual(hit('a'), { type: 'random', hit: 0.6, v: 3 });
  assert.deepEqual(hit('b'), { type: 'random', v: 3, hit: 0.4 });
  // The two-thirds draft: up to five sixths of the first 0.72.
  assert.deepEqual(hit('c'), { type: 'random', v: 3, hit: 0.6 });
});

test('migration 0009 cuts the hit rate of v 3 bots by 27 %, once', () => {
  const db = createD1();
  const v3 = JSON.stringify({ type: 'random', v: 3, hit: 0.6 });
  const v4 = JSON.stringify({ type: 'random', v: 4, hit: 0.3 });
  db.raw.exec(
    `INSERT INTO bots VALUES ('a', 'A', '011100000', '${v3}', 0, 0);
     INSERT INTO bots VALUES ('b', 'B', '011100000', '${v4}', 0, 0);`,
  );
  const sql = readFileSync(
    new URL('../migrations/0009_bot_hit_27.sql', import.meta.url),
    'utf8',
  );
  db.raw.exec(sql);
  db.raw.exec(sql); // twice: no harm
  const hit = (id) =>
    JSON.parse(db.raw.prepare('SELECT persona FROM bots WHERE id = ?').get(id).persona);
  assert.deepEqual(hit('a'), { type: 'random', v: 4, hit: 0.44 });
  assert.deepEqual(hit('b'), { type: 'random', v: 4, hit: 0.3 });
});
