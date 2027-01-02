import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import { test } from 'node:test';
import { ownerOnly, roleOf } from '../src/auth.js';
import { CHUNK_BYTES, Core, LATE_MS, PREPARE_MS } from '../src/core.js';
import { serveFile } from '../src/files.js';
import { GraphError } from '../src/graph.js';

const MINUTE = 60_000;
const DAY = 24 * 60 * MINUTE;
const START = Date.parse('2027-01-10T12:00:00Z');
const AT = '2027-01-12T20:00+03:00';
const PUBLISH = Date.parse(AT);

// Instagram as the API describes it: a container publishes at most once.
function fakeInstagram() {
  const ig = {
    containers: new Map(),
    live: [],
    key: { is_valid: true, expires_at: 0, scopes: ['instagram_basic', 'instagram_content_publish'] },
    fail: {}, // method name → error to throw (once)
    loseAnswer: false,
    nextStatus: 'FINISHED',
  };
  const trap = (name) => {
    const e = ig.fail[name];
    delete ig.fail[name];
    if (e) throw e;
  };
  ig.graph = {
    inspect: async () => {
      trap('inspect');
      return ig.key;
    },
    accounts: async () => [
      { id: '1', username: 'kabaca.app' },
      { id: '2', username: 'ikinci' },
    ],
    createReel: async (userId, token, reel) => {
      trap('createReel');
      const id = `c${ig.containers.size + 1}`;
      ig.containers.set(id, { userId, reel, status: ig.nextStatus });
      return { id };
    },
    containerStatus: async (id) => {
      trap('containerStatus');
      return { status_code: ig.containers.get(id).status };
    },
    publish: async (userId, token, id) => {
      trap('publish');
      const container = ig.containers.get(id);
      if (container.status !== 'FINISHED') throw new GraphError('not ready');
      container.status = 'PUBLISHED';
      ig.live.push(container.reel);
      if (ig.loseAnswer) throw new GraphError('Instagram yanıt vermedi');
      return { id: `m${ig.live.length}` };
    },
    permalink: async (id) => ({ permalink: `https://instagram.com/reel/${id}` }),
  };
  return ig;
}

async function setup() {
  const db = new DatabaseSync(':memory:');
  const ig = fakeInstagram();
  const world = { now: START, alarm: null, ig };
  world.core = new Core({
    sql: (q, ...p) =>
      db.prepare(q).all(...p.map((v) => (v instanceof ArrayBuffer ? new Uint8Array(v) : v))),
    setAlarm: async (t) => { world.alarm = t; },
    graph: ig.graph,
    publicBase: 'https://x.test',
    now: () => world.now,
  });
  // Runs the alarms until the given time, as the runtime would.
  world.runTo = async (time) => {
    while (world.alarm !== null && world.alarm <= time) {
      world.now = Math.max(world.now, world.alarm);
      world.alarm = null;
      await world.core.tick();
    }
    world.now = time;
  };
  await world.core.connect('kabaca.app-token-long-enough');
  const upload = (type, bytes) => world.core.saveFile(type, [bytes]);
  world.video = (await upload('video/mp4', new Uint8Array(10))).id;
  world.cover = (await upload('image/jpeg', new Uint8Array(5))).id;
  world.plan = (more = {}) =>
    world.core.plan({
      account: '@kabaca.app', video: world.video, cover: world.cover,
      caption: 'Merhaba #kabaca', at: AT, ai: true, ...more,
    });
  world.post = (id) => world.core.post(id);
  return world;
}

test('publishes once, on time, with caption, cover and AI label', async () => {
  const w = await setup();
  const { id } = await w.plan();
  await w.runTo(PUBLISH - PREPARE_MS - 1);
  assert.equal(w.ig.containers.size, 0);
  await w.runTo(PUBLISH - 1);
  assert.equal(w.post(id).status, 'ready');
  assert.equal(w.ig.live.length, 0);
  await w.runTo(PUBLISH + 2 * DAY);
  assert.deepEqual(w.ig.live, [{
    videoUrl: `https://x.test/v/${w.video}.mp4`,
    coverUrl: `https://x.test/v/${w.cover}.jpg`,
    caption: 'Merhaba #kabaca', ai: true,
  }]);
  assert.equal(w.post(id).status, 'published');
  assert.match(w.post(id).permalink, /reel\/m1/);
});

test('a lost publish answer does not post twice', async () => {
  const w = await setup();
  const { id } = await w.plan();
  w.ig.loseAnswer = true;
  await w.runTo(PUBLISH + DAY);
  assert.equal(w.ig.live.length, 1);
  assert.equal(w.post(id).status, 'published');
});

test('a refused publish is tried again on the same container', async () => {
  const w = await setup();
  const { id } = await w.plan();
  w.ig.fail.publish = new GraphError('busy');
  await w.runTo(PUBLISH + DAY);
  assert.equal(w.ig.live.length, 1);
  assert.equal(w.ig.containers.size, 1);
  assert.equal(w.post(id).status, 'published');
});

test('an unsettled publish ends as unknown and cannot be replanned', async () => {
  const w = await setup();
  const { id } = await w.plan();
  await w.runTo(PUBLISH - 1);
  w.ig.graph.publish = async () => { throw new GraphError('x'); };
  w.ig.graph.containerStatus = async () => { throw new GraphError('x'); };
  await w.runTo(PUBLISH + DAY);
  assert.equal(w.post(id).status, 'unknown');
  await assert.rejects(w.core.edit(id, { at: '2027-02-01T20:00+03:00' }), /değiştirilemez/);
});

test('a passing upload error is retried, a lasting one fails', async () => {
  const w = await setup();
  const { id } = await w.plan();
  w.ig.fail.createReel = new GraphError('temporary');
  await w.runTo(PUBLISH + MINUTE);
  assert.equal(w.post(id).status, 'published');

  const v = await setup();
  const bad = await v.plan();
  v.ig.nextStatus = 'ERROR';
  await v.runTo(PUBLISH + DAY);
  assert.equal(v.post(bad.id).status, 'failed');
  assert.equal(v.ig.live.length, 0);
  // and can be tried again at a new time
  v.ig.nextStatus = 'FINISHED';
  await v.core.edit(bad.id, { at: '2027-01-20T20:00+03:00' });
  await v.runTo(Date.parse('2027-01-20T20:01+03:00'));
  assert.equal(v.post(bad.id).status, 'published');
});

test('a server that slept past the hour does not post late', async () => {
  const w = await setup();
  const { id } = await w.plan();
  w.now = PUBLISH + LATE_MS + 1;
  await w.core.tick();
  assert.equal(w.post(id).status, 'failed');
  assert.equal(w.ig.live.length, 0);
});

test('cancelling or editing while Instagram answers wins', async () => {
  const w = await setup();
  const { id } = await w.plan();
  const create = w.ig.graph.createReel;
  w.ig.graph.createReel = async (...args) => {
    await w.core.cancel(id);
    return create(...args);
  };
  await w.runTo(PUBLISH + DAY);
  assert.equal(w.post(id).status, 'cancelled');
  assert.equal(w.ig.live.length, 0);
});

test('an edit replaces the prepared caption', async () => {
  const w = await setup();
  const { id } = await w.plan();
  await w.runTo(PUBLISH - MINUTE);
  await w.core.edit(id, { caption: 'Yeni' });
  await w.runTo(PUBLISH + 10 * MINUTE);
  assert.deepEqual(w.ig.live.map((r) => r.caption), ['Yeni']);
});

test('one key connects every account it reaches, and is never shown', async () => {
  const w = await setup();
  const shown = w.core.overview();
  assert.deepEqual(shown.accounts.map((a) => a.username), ['ikinci', 'kabaca.app']);
  assert.ok(!JSON.stringify(shown).includes('token-long-enough'));
  w.ig.key = { ...w.ig.key, scopes: ['instagram_basic'] };
  await assert.rejects(w.core.connect('x'.repeat(30)), /instagram_content_publish/);
  w.ig.key = { is_valid: false };
  await assert.rejects(w.core.connect('x'.repeat(30)), /geçersiz/);
});

test('a dying key is reported before a post is due, and clears', async () => {
  const w = await setup();
  const error = () => w.core.overview().accounts[0].error;
  await w.runTo(START + 2 * DAY);
  assert.equal(error(), null);
  const good = w.ig.key;
  w.ig.key = { ...good, expires_at: (START + 10 * DAY) / 1000 };
  await w.runTo(START + 3 * DAY + 1);
  assert.match(error(), /dolmak üzere/);
  w.ig.key = { ...good, is_valid: false };
  await w.runTo(START + 4 * DAY + 1);
  assert.match(error(), /geçersiz/);
  w.ig.key = good;
  await w.runTo(START + 5 * DAY + 1);
  assert.equal(error(), null);
});

test('bad plans are refused', async () => {
  const w = await setup();
  await assert.rejects(w.plan({ at: '2027-01-12T20:00' }), /saat dilimi/);
  await assert.rejects(w.plan({ at: '2027-01-01T20:00+03:00' }), /geçmişte/);
  await assert.rejects(w.plan({ account: 'yok' }), /Bağlı hesap yok/);
  await assert.rejects(w.plan({ caption: '#a '.repeat(31) }), /30 etiket/);
  await assert.rejects(w.plan({ ai: undefined }), /etiketi/);
  await assert.rejects(w.plan({ video: w.cover }), /Video bulunamadı/);
  await w.plan();
  await assert.rejects(w.plan(), /zaten planlı/);
});

test('files: chunks, ranges, and clean-up after publishing', async () => {
  const w = await setup();
  const bytes = new Uint8Array(CHUNK_BYTES * 2 + 7).map((_, i) => i % 251);
  const { id } = await w.core.saveFile('video/mp4', [
    bytes.subarray(0, 1000), bytes.subarray(1000),
  ]);
  const get = (headers = {}) =>
    serveFile(w.core, new Request('https://x.test/', { headers }), `${id}.mp4`);
  assert.deepEqual(new Uint8Array(await (await get()).arrayBuffer()), bytes);
  const part = await get({ range: `bytes=${CHUNK_BYTES - 3}-${CHUNK_BYTES + 3}` });
  assert.equal(part.status, 206);
  assert.deepEqual(
    new Uint8Array(await part.arrayBuffer()),
    bytes.slice(CHUNK_BYTES - 3, CHUNK_BYTES + 4),
  );
  const tail = await get({ range: 'bytes=-5' });
  assert.deepEqual(new Uint8Array(await tail.arrayBuffer()), bytes.slice(-5));
  assert.equal((await get({ range: `bytes=${bytes.length}-` })).status, 416);
  assert.equal(serveFile(w.core, new Request('https://x.test/'), `${id}.jpg`).status, 404);

  await w.plan({ at: '2027-01-30T20:00+03:00' });
  await w.runTo(START + 9 * DAY);
  assert.equal(w.core.file(id, 'video/mp4'), null); // unused
  assert.ok(w.core.file(w.video, 'video/mp4')); // still planned
  await w.runTo(START + 30 * DAY);
  assert.equal(w.core.file(w.video, 'video/mp4'), null);
});

test('keys: roles, and short or missing secrets never match', async () => {
  const ask = (key, env) =>
    roleOf(new Request('https://x.test/', { headers: key ? { authorization: `Bearer ${key}` } : {} }), env);
  const env = { OWNER_KEY: 'o'.repeat(32), PLANNER_KEY: 'p'.repeat(32) };
  assert.equal(await ask('o'.repeat(32), env), 'owner');
  assert.equal(await ask('p'.repeat(32), env), 'planner');
  assert.equal(await ask('x', env), null);
  assert.equal(await ask(null, env), null);
  assert.equal(await ask('undefined', {}), null);
  assert.equal(await ask('short', { OWNER_KEY: 'short' }), null);
  assert.ok(ownerOnly('/api/connect') && !ownerOnly('/api/posts'));
});
