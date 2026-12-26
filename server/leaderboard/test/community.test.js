import { beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { cleanUp, handle } from '../src/index.js';
import { resetContentCache } from '../src/content.js';
import { createD1 } from './d1.js';

// Day 3 = 2026-11-04, noon in Turkey.
const NOW = Date.UTC(2026, 10, 4, 9);
const DAY = 3;
const ADMIN = 'a-long-enough-admin-token-000000';
const SET = ['a', 'b', 'c', 'd', 'e'];

let env;

function fakeFetch(url) {
  const name = new URL(url).pathname.split('/').pop();
  const body = {
    'manifest.json': { version: 1, questions: 'questions.json', schedule: 'schedule.json' },
    'questions.json': SET.map((id) => ({
      id, text: `${id} kaçtır?`, answer: 100, unit: 'km', kind: 'magnitude',
    })),
    'schedule.json': { days: [SET] },
  }[name];
  return Promise.resolve(Response.json(body));
}

async function call(method, path, body, { ip = '1.2.3.4', token } = {}) {
  const request = new Request(`https://lb.example${path}`, {
    method,
    headers: {
      'cf-connecting-ip': ip,
      ...(token ? { authorization: `Bearer ${token}` } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const response = await handle(request, env, NOW, fakeFetch);
  return { status: response.status, body: await response.json() };
}

/** Joins and sends the day's set with the questions in [hits] exact. */
async function play(n, hits) {
  const { body } = await call('POST', '/v1/register', { nickname: `Oyuncu ${n}` }, { ip: `ip${n}` });
  const r = await call('POST', '/v1/submit', {
    id: body.id,
    token: body.token,
    day: DAY,
    answers: SET.map((q, k) =>
      hits.includes(k) ? { q, low: 100, high: 100 } : { q, low: null, high: null }),
  });
  assert.equal(r.status, 200, JSON.stringify(r.body));
  return body;
}

const stats = async () => (await call('GET', `/v1/day/${DAY}/stats`)).body;

beforeEach(() => {
  env = { DB: createD1(), COMMUNITY_MIN: '3', ADMIN_TOKEN: ADMIN };
  resetContentCache();
});

test("the day's statistics: points and each question's hit rate, no names", async () => {
  await play(1, [0, 1, 2, 3, 4]);
  await play(2, [0]);
  assert.deepEqual(await stats(), { day: DAY, players: 2, scores: null, questions: null });
  await play(3, [0, 4]);
  await play(4, [0]);
  assert.deepEqual(await stats(), {
    day: DAY,
    players: 4,
    scores: [[20, 2], [140, 1], [500, 1]],
    questions: [100, 25, 25, 25, 50],
  });
});

test('hidden players are left out, and scores without a hit mask only count as points', async () => {
  for (const n of [1, 2, 3, 4]) await play(n, [0]);
  env.DB.raw.exec("UPDATE players SET hidden = 1 WHERE nickname = 'Oyuncu 1'");
  assert.equal((await stats()).players, 3);
  env.DB.raw.exec('UPDATE scores SET hit_mask = NULL');
  const old = await stats();
  assert.deepEqual(old.scores, [[20, 3]]);
  assert.equal(old.questions, null);
  assert.equal((await call('GET', '/v1/day/400/stats')).status, 404);
});

test('a reported question reaches the panel once per reporter and can be dismissed', async () => {
  const report = (question, reason, ip) =>
    call('POST', '/v1/question-report', { question, reason }, { ip });
  assert.equal((await report('a', 'answer', 'x')).status, 200);
  assert.equal((await report('a', 'typo', 'x')).status, 200); // replaces
  assert.equal((await report('a', 'answer', 'y')).status, 200);
  assert.equal((await report('dist:Q1:Q2', 'unclear', 'x')).status, 200);
  assert.equal((await report('a', 'other', 'x')).status, 400);
  assert.equal((await report('a b', 'answer', 'x')).status, 400);
  assert.equal((await report(undefined, 'answer', 'x')).status, 400);

  assert.equal((await call('GET', '/v1/admin/questions')).status, 401);
  const list = async () =>
    (await call('GET', '/v1/admin/questions', undefined, { token: ADMIN })).body.questions;
  const [first, second] = await list();
  assert.equal(first.id, 'a');
  assert.equal(first.text, 'a kaçtır?');
  assert.equal(first.answer, '100 km');
  assert.equal(first.reports, 2);
  assert.deepEqual(first.reasons, { answer: 1, typo: 1 });
  assert.equal(first.last, NOW);
  assert.equal(first.open, true);
  assert.equal(second.id, 'dist:Q1:Q2');
  assert.equal(second.text, null);

  const done = await call(
    'POST', '/v1/admin/action', { action: 'dismiss_question', question: 'a' }, { token: ADMIN },
  );
  assert.equal(done.status, 200);
  assert.deepEqual((await list()).map((q) => q.id), ['dist:Q1:Q2']);

  await cleanUp(env, NOW + 29 * 86400_000);
  assert.equal((await list()).length, 1);
  await cleanUp(env, NOW + 31 * 86400_000);
  assert.equal((await list()).length, 0);
});
