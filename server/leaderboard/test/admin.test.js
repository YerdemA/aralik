import { beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { handle } from '../src/index.js';
import { quantile } from '../src/admin_stats.js';
import { resetContentCache } from '../src/content.js';
import { createD1 } from './d1.js';

// Day 9 = 2026-11-10, noon in Turkey.
const NOW = Date.UTC(2026, 10, 10, 9);
const DAY = 9;
const DAY_MS = 86400_000;
const ADMIN = 'a-long-enough-admin-token-000000';
const SET = ['a', 'b', 'c', 'd', 'e'];

let env;

function fakeFetch(url) {
  const name = new URL(url).pathname.split('/').pop();
  const body = {
    'manifest.json': { version: 7, questions: 'questions.json', schedule: 'schedule.json' },
    'questions.json': SET.map((id) => ({
      id, text: `Şu ${id} kaçtır?`, answer: 100, unit: 'km', kind: 'magnitude', category: 'bilim',
    })),
    'schedule.json': { days: [SET] },
    'places.json': {
      world: [{ id: 'Q1', name: 'Paris', lat: 48.85, lon: 2.35 }],
      tr: [{ id: 'Q2', name: 'Sivas', lat: 39.75, lon: 37.02 }],
    },
  }[name];
  return Promise.resolve(Response.json(body));
}

async function call(method, path, body, { ip = '1', token, app, now = NOW } = {}) {
  const request = new Request(`https://lb.example${path}`, {
    method,
    headers: {
      'cf-connecting-ip': ip,
      ...(app ? { 'user-agent': app } : {}),
      ...(token ? { authorization: `Bearer ${token}` } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const response = await handle(request, env, now, fakeFetch);
  return { status: response.status, body: await response.json() };
}

const get = async (path, token = ADMIN) => {
  const r = await call('GET', `/v1/admin/${path}`, undefined, { token });
  assert.equal(r.status, 200, `${path}: ${JSON.stringify(r.body)}`);
  return r.body;
};
const act = (body, token = ADMIN) => call('POST', '/v1/admin/action', body, { token });

let ips = 0;
/** Joins as [name] from [app] and sends the sets of [days], hitting [hits]. */
async function play(name, { app, days = [DAY], hits = 1 } = {}) {
  const ip = `p${ips++}`;
  const first = NOW + (Math.min(...days, DAY) - DAY) * DAY_MS;
  const { body } = await call('POST', '/v1/register', { nickname: name }, { ip, app, now: first });
  for (const day of days) {
    const r = await call('POST', '/v1/submit', {
      id: body.id, token: body.token, day,
      answers: SET.map((q, k) => (k < hits ? { q, low: 100, high: 100 } : { q, low: null, high: null })),
    }, { app, now: NOW + (day - DAY) * DAY_MS });
    assert.equal(r.status, 200, JSON.stringify(r.body));
  }
  return body;
}
const report = (name, ip, app) => call('POST', '/v1/report', { name, place: 'duel' }, { ip, app });

beforeEach(() => {
  env = { DB: createD1(), ADMIN_TOKEN: ADMIN };
  resetContentCache();
});

test('the app names its store and build; an old one without a build keeps the last', async () => {
  const p = await play('Ayşe', { app: 'Kabaca-iOS' });
  const row = () => env.DB.raw.prepare('SELECT platform, app_build AS build FROM players').get();
  assert.deepEqual({ ...row() }, { platform: 'ios', build: null });
  await call('POST', '/v1/submit', { id: p.id, token: p.token, day: 99 }, { app: 'Kabaca-Android/18' });
  assert.deepEqual({ ...row() }, { platform: 'android', build: 18 });
  await call('POST', '/v1/submit', { id: p.id, token: p.token, day: 99 }, { app: 'Dart/3.9 (dart:io)' });
  assert.deepEqual({ ...row() }, { platform: 'android', build: 18 });
});

test('players: every page of them, by store, status and order', async () => {
  await play('Ayşe', { app: 'Kabaca-iOS/18', days: [7, 8, 9], hits: 2 });
  await play('Bora', { app: 'Kabaca-Android/18', hits: 5 });
  await play('Şeyma', { days: [] });
  env.DB.raw.exec(`INSERT INTO players (id, token_hash, nickname, nickname_key, created_at)
    VALUES ('bot', '', 'Ece.K', 'ecek', 1); INSERT INTO bots VALUES ('bot', 'Ece.K', '', '{}', 0, 1)`);
  const names = async (query) => (await get(`players?${query}`)).players.map((p) => p.name);

  const all = await get('players?sort=days');
  assert.equal(all.total, 3);
  assert.deepEqual(all.players.map((p) => [p.name, p.platform, p.days]),
    [['Ayşe', 'ios', 3], ['Bora', 'android', 1], ['Şeyma', null, 0]]);
  assert.deepEqual(await names('sort=name&dir=asc&limit=1&offset=1'), ['Bora']);
  assert.deepEqual(await names('platform=ios'), ['Ayşe']);
  assert.deepEqual(await names('platform=unknown'), ['Şeyma']);
  assert.deepEqual(await names('q=sey'), ['Şeyma']);
  assert.deepEqual(await names('status=never'), ['Şeyma']);
  assert.deepEqual(await names('status=suspect'), ['Bora']);
  assert.deepEqual(await names('status=bots'), ['Ece.K']);
  // Unknown filters and orders fall back; nothing reaches the SQL.
  assert.equal((await names('status=constructor&sort=1;drop&platform=x')).length, 3);

  const one = await get(`player?name=${encodeURIComponent('Ayşe')}`);
  assert.equal(one.streak, 3);
  assert.deepEqual(one.scores.map((s) => [s.day, s.hits, s.rank]), [[9, 2, 2], [8, 2, 1], [7, 2, 1]]);
  assert.deepEqual(one.scores[0].questions[1], { id: 'b', hit: true });
});

test('a report shows its store and reporter, and is closed by a decision until the next one', async () => {
  await play('Kaplan');
  await report('Kaplan', 'x', 'Kabaca-iOS/18');
  await report('Hayalet', 'x', 'Kabaca-iOS/18');
  await report('Kaplan', 'y', 'Kabaca-Android');
  const { reports } = await get('reports');
  assert.deepEqual(reports.map((r) => [r.name, r.reports, r.player, r.open]),
    [['Kaplan', 2, true, true], ['Hayalet', 1, false, true]]);
  const mine = reports[0].items.find((i) => i.platform === 'ios');
  assert.equal(mine.reporterTotal, 2);
  assert.equal(mine.build, 18);
  assert.equal((await get('reports?platform=android')).reports.length, 1);
  assert.equal((await get('counts')).reports, 2);

  assert.equal((await act({ action: 'hide', name: 'Kaplan', note: 'bakıldı' })).body.hidden, true);
  assert.equal((await get('counts')).reports, 1);
  const { log } = await get('log');
  assert.deepEqual([log[0].actor, log[0].action, log[0].label, log[0].note],
    ['panel', 'hide', 'Kaplan', 'bakıldı']);

  // A muted reporter is told nothing, and is not heard.
  assert.equal((await act({ action: 'mute', reporter: mine.reporter })).status, 200);
  assert.deepEqual(await report('Şeyma', 'x'), { status: 200, body: { ok: true } });
  assert.equal((await get('reports')).reports.length, 2);
  await act({ action: 'unmute', reporter: mine.reporter });
  await report('Şeyma', 'x');
  assert.equal((await get('reports')).reports.length, 3);
});

test('moderating a player: a neutral name, a score, the account', async () => {
  const p = await play('Kaplan', { hits: 5 });
  assert.equal((await get('suspects')).suspects.length, 1);
  await act({ action: 'clear_suspect', name: 'Kaplan', day: DAY });
  assert.equal((await get('suspects')).suspects.length, 0);
  await act({ action: 'hide', name: 'Kaplan' });

  const { name, hidden } = (await act({ action: 'reset_name', name: 'Kaplan' })).body;
  assert.match(name, /^Oyuncu \d{4}$/);
  assert.equal(hidden, false);
  assert.equal((await call('POST', '/v1/register', { nickname: 'Kaplan' })).body.error, 'blocked_nickname');
  // Its player may pick another name at once.
  const renamed = await call('POST', '/v1/rename', { id: p.id, token: p.token, nickname: 'Pars' });
  assert.equal(renamed.status, 200);

  await act({ action: 'delete_score', name: 'Pars', day: DAY });
  assert.equal((await get('player?name=Pars')).scores.length, 0);
  assert.equal((await act({ action: 'delete_player', name: 'Pars' })).body.player, false);
  assert.equal((await act({ action: 'delete_player', name: 'Pars' })).status, 404);
  assert.ok(!JSON.stringify(await get('log')).includes('Pars'));
});

test('questions: details, search, and a correction from the panel to the check', async () => {
  for (const n of [1, 2, 3]) await play(`Oyuncu ${n}`, { hits: 1 });
  const send = (question) => call('POST', '/v1/question-report', { question, reason: 'answer' });
  for (const q of ['b', 'dist:Q1:Q2', 'math:carpma:1:5']) assert.equal((await send(q)).status, 200);
  const { questions } = await get('questions');
  const by = Object.fromEntries(questions.map((q) => [q.id, q]));
  assert.equal(by['dist:Q1:Q2'].text, 'Paris ile Sivas arası kuş uçuşu kaç kilometredir?');
  assert.match(by['dist:Q1:Q2'].answer, /^2[89]\d\d km$/);
  assert.ok(by['math:carpma:1:5'].answer);

  const detail = await get('question?id=a');
  assert.deepEqual(detail.days, [{ day: 0, place: 1, players: 0, hits: 0, future: false }]);
  assert.deepEqual((await get('question-search?q=SU%20kac')).total, 5);
  assert.equal((await get('question-search?q=')).total, 0);

  assert.equal((await act({ action: 'fix_question', question: 'b', answer: 100 })).body.error, 'nothing_to_fix');
  assert.equal((await act({ action: 'fix_question', question: 'math:carpma:1:5', answer: 1 })).body.error, 'not_in_bank');
  await act({ action: 'fix_question', question: 'b', answer: 120, note: 'yeni sayım' });
  await act({ action: 'fix_question', question: 'b', answer: 121 });
  const { fixes } = await get('inbox');
  assert.equal(fixes.length, 1);
  assert.equal(fixes[0].answer, 121);
  assert.equal(fixes[0].current.value, 100);
});

test('the bridge key: made and withdrawn in the panel, with fewer rights and always a note', async () => {
  await play('Kaplan');
  await report('Kaplan', 'x');
  await act({ action: 'fix_question', question: 'b', answer: 121 });
  assert.equal((await get('bridge')).key, null);
  const { key } = (await act({ action: 'make_key' })).body;
  assert.equal(env.DB.raw.prepare('SELECT hash FROM bridge_key').get().hash.includes(key.slice(3)), false);

  const inbox = await get('inbox', key);
  assert.deepEqual(inbox.names.map((n) => n.name), ['Kaplan']);
  assert.equal((await get('bridge')).key.used, NOW);

  assert.equal((await act({ action: 'ban', name: 'Kaplan' }, key)).body.error, 'note_needed');
  for (const action of ['delete_player', 'delete_score', 'reset_name', 'make_key', 'drop_key', 'mute', 'fix_question']) {
    assert.equal((await act({ action, name: 'Kaplan', day: DAY, note: 'x' }, key)).status, 403, action);
  }
  assert.equal((await act({ action: 'ban', name: 'Kaplan', note: 'hakaret' }, key)).body.banned, true);
  assert.equal((await act({ action: 'close_fix', fix: inbox.fixes[0].fix, note: 'PR 20' }, key)).status, 200);
  const after = await get('inbox', key);
  assert.deepEqual([after.names, after.fixes], [[], []]);
  assert.equal((await get('bridge')).recent.length, 2);

  for (let i = 0; i < 58; i++) await act({ action: 'hide', name: 'Kaplan', note: 'x' }, key);
  assert.equal((await act({ action: 'hide', name: 'Kaplan', note: 'x' }, key)).body.error, 'daily_limit');

  // A new key ends the old one; so does withdrawing.
  const next = (await act({ action: 'make_key' })).body.key;
  assert.equal((await act({ action: 'hide', name: 'Kaplan', note: 'x' }, key)).status, 401);
  await act({ action: 'drop_key' });
  assert.equal((await call('GET', '/v1/admin/inbox', undefined, { token: next })).status, 401);
});

test('the overview counts players, stores, returning players and questions', async () => {
  await play('Ayşe', { app: 'Kabaca-iOS/18', days: [1, 2, 8, 9], hits: 2 });
  for (const n of [1, 2, 3, 4]) await play(`Bora ${n}`, { app: 'Kabaca-Android/18', hits: 1 });
  const all = await get('overview?range=7');
  assert.equal(all.days.length, 7);
  assert.deepEqual(all.days.at(-1), {
    day: 9, players: 5, ios: 1, android: 4, hits: 6, low: 20, median: 20, high: 20,
    joined: 4, joinedIos: 0, joinedAndroid: 4,
  });
  assert.equal(all.period.active, 5);
  assert.equal(all.previous, null); // day 3 – 7 would be before the first day
  assert.deepEqual(all.stores, { android: { players: 4, active: 4 }, ios: { players: 1, active: 1 } });
  assert.deepEqual(all.cohorts, [
    { from: 7, players: 4, weeks: [4] },
    { from: 0, players: 1, weeks: [1, 1] },
  ]);
  assert.equal(all.easiest.length, 0);
  assert.deepEqual(all.hardest.map((q) => q.rate), [0, 0, 0, 20, 100]);
  assert.equal(all.hours[12], 6);

  const ios = await get('overview?range=0&platform=ios');
  assert.equal(ios.totals.players, 1);
  assert.equal(ios.period.sets, 4);
  assert.equal(ios.days.length, 10);
});

test('quantile of grouped values', () => {
  assert.equal(quantile([], 0.5), null);
  assert.equal(quantile([[10, 1], [20, 2], [90, 1]], 0.5), 20);
  assert.equal(quantile([[10, 1], [20, 2], [90, 1]], 0.25), 10);
  assert.equal(quantile([[10, 1], [20, 2], [90, 1]], 1), 90);
});
