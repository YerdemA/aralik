// The rules of the publisher, free of the Workers runtime so they can be
// tested with node. publisher.js wraps this in a Durable Object.
//
// A post moves: planned → processing (Instagram downloads the video) →
// ready → publishing → published. 'next_at' is when to look at it again and
// the single alarm is set to the earliest one.
//
// A post must never go out twice. An Instagram container can be published
// only once, so a publish whose answer was lost is retried on the SAME
// container, after asking its status. If that cannot be settled the post
// ends as 'unknown' and a person looks at the profile.

import { GraphError } from './graph.js';

const MINUTE = 60_000;
const DAY = 24 * 60 * MINUTE;

export const PREPARE_MS = 30 * MINUTE; // container made this long before
export const LATE_MS = 60 * MINUTE; // after this, don't post at an odd hour
export const MAX_ATTEMPTS = 5;
export const CHUNK_BYTES = 1_500_000; // a stored row may hold 2 MB
export const MAX_FILE_BYTES = 100_000_000; // Cloudflare's request limit
const CHECK_EVERY_MS = DAY;
const WARN_MS = 14 * DAY; // a key that ends is reported this long before
const SCOPES = ['instagram_basic', 'instagram_content_publish'];
const KEEP_FILES_MS = 7 * DAY;

const SCHEMA = `
CREATE TABLE IF NOT EXISTS ig_accounts (
  user_id TEXT PRIMARY KEY, username TEXT NOT NULL, token TEXT NOT NULL,
  expires_at INTEGER NOT NULL, check_at INTEGER NOT NULL, error TEXT);
CREATE TABLE IF NOT EXISTS files (
  id TEXT PRIMARY KEY, type TEXT NOT NULL, size INTEGER, created_at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS chunks (
  file_id TEXT NOT NULL, n INTEGER NOT NULL, data BLOB NOT NULL,
  PRIMARY KEY (file_id, n));
CREATE TABLE IF NOT EXISTS posts (
  id TEXT PRIMARY KEY, user_id TEXT NOT NULL, video TEXT NOT NULL, cover TEXT,
  caption TEXT NOT NULL, ai INTEGER NOT NULL, publish_at INTEGER NOT NULL,
  status TEXT NOT NULL, next_at INTEGER, attempts INTEGER NOT NULL DEFAULT 0,
  rev INTEGER NOT NULL DEFAULT 0, container_id TEXT, media_id TEXT,
  permalink TEXT, error TEXT, created_at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value INTEGER);
`;

export class UserError extends Error {
  constructor(message, status = 400) {
    super(message);
    this.status = status;
  }
}

export const newId = () =>
  [...crypto.getRandomValues(new Uint8Array(16))]
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');

export function checkCaption(caption) {
  if (typeof caption !== 'string') throw new UserError('Açıklama eksik');
  if ([...caption].length > 2200) {
    throw new UserError('Açıklama en fazla 2200 karakter olabilir');
  }
  if ((caption.match(/#[\p{L}\p{N}_]+/gu) ?? []).length > 30) {
    throw new UserError('En fazla 30 etiket olabilir');
  }
  if ((caption.match(/@[\w.]+/g) ?? []).length > 20) {
    throw new UserError('En fazla 20 kişi etiketlenebilir');
  }
  return caption;
}

export function parseTime(text, now) {
  // The offset is required, so a time can never be read in the wrong zone.
  const ok =
    typeof text === 'string' &&
    /^\d{4}-\d\d-\d\dT\d\d:\d\d(:\d\d(\.\d+)?)?(Z|[+-]\d\d:\d\d)$/.test(text);
  const time = ok ? Date.parse(text) : NaN;
  if (Number.isNaN(time)) {
    throw new UserError('Zaman saat dilimiyle yazılmalı: 2027-01-12T20:00+03:00');
  }
  if (time < now) throw new UserError('Zaman geçmişte');
  return time;
}

export class Core {
  // sql(query, ...params) returns the rows as an array.
  constructor({ sql, setAlarm, graph, publicBase, now = Date.now }) {
    Object.assign(this, { sql, setAlarm, graph, publicBase, now });
    for (const statement of SCHEMA.split(';')) {
      if (statement.trim()) sql(statement);
    }
  }

  // ---- accounts

  // One key may open several accounts; all of them are connected.
  async connect(token) {
    if (typeof token !== 'string' || token.trim().length < 20) {
      throw new UserError('Anahtar eksik');
    }
    token = token.trim();
    const { expiresAt, problem } = await this.inspect(token);
    if (problem) throw new UserError(problem);
    const accounts = await this.graph.accounts(token);
    if (!accounts?.length) {
      throw new UserError('Bu anahtara atanmış Instagram hesabı yok');
    }
    for (const { id, username } of accounts) {
      this.sql(
        `INSERT INTO ig_accounts (user_id, username, token, expires_at, check_at, error)
         VALUES (?, ?, ?, ?, ?, NULL)
         ON CONFLICT (user_id) DO UPDATE SET username = excluded.username,
           token = excluded.token, expires_at = excluded.expires_at,
           check_at = excluded.check_at, error = NULL`,
        String(id),
        username,
        token,
        expiresAt,
        this.now() + CHECK_EVERY_MS,
      );
    }
    await this.schedule();
    return { accounts: accounts.map((a) => a.username) };
  }

  // expiresAt 0: the key does not end by itself.
  async inspect(token) {
    const info = await this.graph.inspect(token);
    const expiresAt = (info.expires_at ?? 0) * 1000;
    const missing = SCOPES.filter((s) => !info.scopes?.includes(s));
    let problem = null;
    if (!info.is_valid) problem = 'Anahtar geçersiz, yenisi alınmalı';
    else if (missing.length) problem = `Anahtarda izin eksik: ${missing.join(', ')}`;
    return { expiresAt, problem };
  }

  async disconnect(username) {
    const account = this.account(username);
    const [busy] = this.sql(
      `SELECT 1 FROM posts WHERE user_id = ? AND status = 'publishing'`,
      account.user_id,
    );
    if (busy) throw new UserError('Şu anda bir video yayınlanıyor', 409);
    this.sql(
      `UPDATE posts SET status = 'cancelled', next_at = NULL, rev = rev + 1
       WHERE user_id = ? AND status IN ('planned', 'processing', 'ready')`,
      account.user_id,
    );
    this.sql('DELETE FROM ig_accounts WHERE user_id = ?', account.user_id);
    await this.schedule();
  }

  account(username) {
    const [account] = this.sql(
      'SELECT * FROM ig_accounts WHERE username = ?',
      String(username ?? '').replace(/^@/, '').toLowerCase(),
    );
    if (!account) throw new UserError(`Bağlı hesap yok: ${username}`, 404);
    return account;
  }

  // ---- files

  async saveFile(type, body) {
    if (!['video/mp4', 'image/jpeg'].includes(type)) {
      throw new UserError('Yalnızca MP4 video ve JPEG kapak yüklenebilir', 415);
    }
    if (!body) throw new UserError('Dosya boş');
    const id = newId();
    this.sql(
      'INSERT INTO files (id, type, size, created_at) VALUES (?, ?, NULL, ?)',
      id,
      type,
      this.now(),
    );
    let size = 0;
    let n = 0;
    let filled = 0;
    let buffer = new Uint8Array(CHUNK_BYTES);
    const flush = () => {
      this.sql(
        'INSERT INTO chunks (file_id, n, data) VALUES (?, ?, ?)',
        id,
        n++,
        buffer.slice(0, filled).buffer,
      );
      filled = 0;
    };
    try {
      for await (let part of body) {
        size += part.length;
        if (size > MAX_FILE_BYTES) throw new UserError('Dosya çok büyük', 413);
        while (part.length) {
          const take = Math.min(part.length, CHUNK_BYTES - filled);
          buffer.set(part.subarray(0, take), filled);
          filled += take;
          part = part.subarray(take);
          if (filled === CHUNK_BYTES) flush();
        }
      }
      if (filled) flush();
      if (!size) throw new UserError('Dosya boş');
    } catch (e) {
      this.deleteFile(id);
      throw e;
    }
    this.sql('UPDATE files SET size = ? WHERE id = ?', size, id);
    await this.schedule();
    return { id, size };
  }

  deleteFile(id) {
    this.sql('DELETE FROM chunks WHERE file_id = ?', id);
    this.sql('DELETE FROM files WHERE id = ?', id);
  }

  // Complete files only.
  file(id, type) {
    const [file] = this.sql(
      'SELECT * FROM files WHERE id = ? AND type = ? AND size IS NOT NULL',
      String(id ?? ''),
      type,
    );
    return file ?? null;
  }

  // Bytes from..to (inclusive), one stored chunk at a time.
  *read(id, from, to) {
    for (let n = Math.floor(from / CHUNK_BYTES); n * CHUNK_BYTES <= to; n++) {
      const [row] = this.sql(
        'SELECT data FROM chunks WHERE file_id = ? AND n = ?',
        id,
        n,
      );
      if (!row) return;
      const start = n * CHUNK_BYTES;
      yield new Uint8Array(row.data).slice(
        Math.max(0, from - start),
        to - start + 1,
      );
    }
  }

  // ---- posts

  async plan({ account, video, cover, caption, at, ai }) {
    const now = this.now();
    const { user_id } = this.account(account);
    if (!this.file(video, 'video/mp4')) throw new UserError('Video bulunamadı');
    if (cover && !this.file(cover, 'image/jpeg')) {
      throw new UserError('Kapak bulunamadı');
    }
    if (typeof ai !== 'boolean') {
      throw new UserError('Yapay zekâ etiketi belirtilmeli');
    }
    const publishAt = parseTime(at, now);
    checkCaption(caption);
    const [twin] = this.sql(
      `SELECT 1 FROM posts WHERE video = ? AND user_id = ? AND status <> 'cancelled'`,
      video,
      user_id,
    );
    if (twin) throw new UserError('Bu video zaten planlı', 409);
    const id = newId().slice(0, 8);
    this.sql(
      `INSERT INTO posts (id, user_id, video, cover, caption, ai, publish_at,
         status, next_at, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, 'planned', ?, ?)`,
      id,
      user_id,
      video,
      cover ?? null,
      caption,
      ai ? 1 : 0,
      publishAt,
      publishAt - PREPARE_MS,
      now,
    );
    await this.schedule();
    return { id };
  }

  post(id) {
    const [post] = this.sql('SELECT * FROM posts WHERE id = ?', String(id));
    if (!post) throw new UserError('Gönderi bulunamadı', 404);
    return post;
  }

  // Changing anything starts over with a new container, since the old one
  // holds the old caption. Also how a failed post is tried again.
  async edit(id, { at, caption }) {
    const post = this.post(id);
    if (!['planned', 'processing', 'ready', 'failed'].includes(post.status)) {
      throw new UserError('Bu gönderi artık değiştirilemez', 409);
    }
    if (!this.file(post.video, 'video/mp4')) {
      throw new UserError('Videonun dosyası silinmiş, yeniden yükle', 409);
    }
    const publishAt =
      at === undefined && post.publish_at >= this.now()
        ? post.publish_at
        : parseTime(at, this.now());
    const text = caption === undefined ? post.caption : checkCaption(caption);
    this.sql(
      `UPDATE posts SET publish_at = ?, caption = ?, status = 'planned',
         next_at = ?, attempts = 0, container_id = NULL, error = NULL,
         rev = rev + 1
       WHERE id = ?`,
      publishAt,
      text,
      publishAt - PREPARE_MS,
      id,
    );
    await this.schedule();
  }

  async cancel(id) {
    const post = this.post(id);
    if (!['planned', 'processing', 'ready', 'failed'].includes(post.status)) {
      throw new UserError('Bu gönderi artık iptal edilemez', 409);
    }
    this.sql(
      `UPDATE posts SET status = 'cancelled', next_at = NULL, rev = rev + 1
       WHERE id = ?`,
      id,
    );
    await this.schedule();
  }

  // Tokens never leave the server.
  overview() {
    const iso = (ms) => new Date(ms).toISOString();
    return {
      accounts: this.sql(
        'SELECT username, expires_at, error FROM ig_accounts ORDER BY username',
      ).map((a) => ({ ...a, expires_at: a.expires_at ? iso(a.expires_at) : null })),
      posts: this.sql(
        `SELECT p.id, a.username AS account, p.caption, p.ai, p.publish_at,
           p.status, p.permalink, p.error, p.video, p.cover
         FROM posts p LEFT JOIN ig_accounts a ON a.user_id = p.user_id
         ORDER BY p.publish_at DESC LIMIT 100`,
      ).map((p) => ({ ...p, ai: !!p.ai, publish_at: iso(p.publish_at) })),
    };
  }

  // ---- the clock

  async schedule() {
    const [clean] = this.sql(`SELECT value FROM meta WHERE key = 'clean_at'`);
    const [work] = this.sql(
      `SELECT MIN(t) AS t FROM (
         SELECT next_at AS t FROM posts WHERE next_at IS NOT NULL
         UNION ALL SELECT check_at FROM ig_accounts)`,
    );
    const cleanAt = clean?.value ?? this.now() + DAY;
    await this.setAlarm(
      Math.max(this.now() + 1000, Math.min(work.t ?? Infinity, cleanAt)),
    );
  }

  async tick() {
    const now = this.now();
    try {
      for (const post of this.sql(
        'SELECT * FROM posts WHERE next_at <= ? ORDER BY next_at',
        now,
      )) {
        await this.step(post);
      }
      for (const account of this.sql(
        'SELECT * FROM ig_accounts WHERE check_at <= ?',
        now,
      )) {
        await this.check(account);
      }
      this.clean();
    } finally {
      await this.schedule();
    }
  }

  // Writes only if nobody edited or cancelled the post while we waited for
  // Instagram. Returns whether it wrote.
  update(post, fields) {
    const names = Object.keys(fields);
    return (
      this.sql(
        `UPDATE posts SET ${names.map((n) => `${n} = ?`).join(', ')}
         WHERE id = ? AND rev = ? RETURNING id`,
        ...Object.values(fields),
        post.id,
        post.rev,
      ).length > 0
    );
  }

  async step(post) {
    const now = this.now();
    const [account] = this.sql(
      'SELECT * FROM ig_accounts WHERE user_id = ?',
      post.user_id,
    );
    const late = now > post.publish_at + LATE_MS;
    const fail = (error) =>
      this.update(post, { status: 'failed', next_at: null, error });
    const retry = (e, fields = {}) => {
      const attempts = post.attempts + 1;
      const error = e.message;
      if (e.tokenDead) {
        this.sql(
          'UPDATE ig_accounts SET error = ? WHERE user_id = ?',
          error,
          post.user_id,
        );
      }
      if (attempts >= MAX_ATTEMPTS) return fail(error);
      return this.update(post, {
        attempts,
        error,
        next_at: now + attempts * 2 * MINUTE,
        ...fields,
      });
    };
    if (!account) return fail('Hesap bağlı değil');

    if (post.status === 'publishing') return this.settle(post, account, late);
    if (late) return fail(post.error ?? 'Zamanında yayınlanamadı');

    try {
      if (post.status === 'planned') {
        const made = await this.graph.createReel(post.user_id, account.token, {
          videoUrl: `${this.publicBase}/v/${post.video}.mp4`,
          coverUrl: post.cover && `${this.publicBase}/v/${post.cover}.jpg`,
          caption: post.caption,
          ai: !!post.ai,
        });
        this.update(post, {
          status: 'processing',
          container_id: made.id,
          next_at: this.now() + MINUTE,
        });
      } else if (post.status === 'processing') {
        const { status_code, status } = await this.graph.containerStatus(
          post.container_id,
          account.token,
        );
        if (status_code === 'FINISHED') {
          this.update(post, {
            status: 'ready',
            next_at: Math.max(this.now(), post.publish_at),
            error: null,
          });
        } else if (status_code === 'IN_PROGRESS') {
          this.update(post, { next_at: this.now() + MINUTE });
        } else {
          retry(new GraphError(status ?? `Video işlenemedi: ${status_code}`), {
            status: 'planned',
            container_id: null,
          });
        }
      } else if (post.status === 'ready') {
        // Stored before the call: whatever happens next, this container is
        // the only one that may be published for this post.
        if (!this.update(post, { status: 'publishing', attempts: 0 })) return;
        await this.publish({ ...post, attempts: 0 }, account);
      }
    } catch (e) {
      if (!(e instanceof GraphError)) throw e;
      retry(e);
    }
  }

  async publish(post, account) {
    let media;
    try {
      media = await this.graph.publish(
        post.user_id,
        account.token,
        post.container_id,
      );
    } catch (e) {
      if (!(e instanceof GraphError)) throw e;
      this.update(post, {
        attempts: post.attempts + 1,
        error: e.message,
        next_at: this.now() + MINUTE,
      });
      return;
    }
    this.update(post, {
      status: 'published',
      media_id: media.id,
      next_at: null,
      error: null,
    });
    try {
      const { permalink } = await this.graph.permalink(media.id, account.token);
      this.update(post, { permalink });
    } catch {
      // Only the link is missing.
    }
  }

  // A publish whose answer was an error or never came.
  async settle(post, account, late) {
    let code;
    try {
      code = (
        await this.graph.containerStatus(post.container_id, account.token)
      ).status_code;
    } catch (e) {
      if (!(e instanceof GraphError)) throw e;
    }
    if (code === 'PUBLISHED') {
      this.update(post, { status: 'published', next_at: null, error: null });
    } else if (code === 'FINISHED') {
      if (late || post.attempts >= MAX_ATTEMPTS) {
        this.update(post, { status: 'failed', next_at: null });
      } else {
        await this.publish(post, account);
      }
    } else if (code === 'ERROR' || code === 'EXPIRED') {
      this.update(post, { status: 'failed', next_at: null });
    } else if (late) {
      this.update(post, {
        status: 'unknown',
        next_at: null,
        error: 'Yayınlanıp yayınlanmadığı anlaşılamadı, profile bak',
      });
    } else {
      this.update(post, { next_at: this.now() + 2 * MINUTE });
    }
  }

  // Once a day: would this key still publish? Shown in the panel before a
  // post is due, instead of after it failed.
  async check(account) {
    const now = this.now();
    let error;
    let expiresAt = account.expires_at;
    try {
      const info = await this.inspect(account.token);
      expiresAt = info.expiresAt;
      error = info.problem;
      if (!error && expiresAt && expiresAt < now + WARN_MS) {
        error = 'Anahtarın süresi dolmak üzere, yenisi alınmalı';
      }
    } catch (e) {
      if (!(e instanceof GraphError)) throw e;
      error = e.message;
    }
    this.sql(
      `UPDATE ig_accounts SET check_at = ?, expires_at = ?, error = ?
       WHERE user_id = ? AND token = ?`,
      now + CHECK_EVERY_MS,
      expiresAt,
      error,
      account.user_id,
      account.token,
    );
  }

  // Once a day: files no post needs any more.
  clean() {
    const now = this.now();
    const [row] = this.sql(`SELECT value FROM meta WHERE key = 'clean_at'`);
    if (row && row.value > now) return;
    for (const { id } of this.sql(
      `SELECT id FROM files WHERE created_at < ? AND id NOT IN (
         SELECT video FROM posts WHERE status NOT IN ('published', 'cancelled')
         UNION SELECT cover FROM posts
         WHERE cover IS NOT NULL AND status NOT IN ('published', 'cancelled'))`,
      now - KEEP_FILES_MS,
    )) {
      this.deleteFile(id);
    }
    this.sql(
      `INSERT INTO meta (key, value) VALUES ('clean_at', ?)
       ON CONFLICT (key) DO UPDATE SET value = excluded.value`,
      now + DAY,
    );
  }
}
