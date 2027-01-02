// The one Durable Object that holds the accounts, the plan and the files.
// The rules are in core.js.

import { DurableObject } from 'cloudflare:workers';
import { Core, UserError } from './core.js';
import { createGraph, GraphError } from './graph.js';
import { serveFile } from './files.js';

export class Publisher extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.core = new Core({
      sql: (query, ...params) => ctx.storage.sql.exec(query, ...params).toArray(),
      setAlarm: (time) => ctx.storage.setAlarm(time),
      graph: createGraph({
        base: env.GRAPH_BASE,
        version: env.GRAPH_VERSION,
        fetch: (...args) => fetch(...args),
      }),
      publicBase: env.PUBLIC_BASE,
    });
  }

  alarm() {
    return this.core.tick();
  }

  async fetch(request) {
    try {
      return await this.route(request);
    } catch (e) {
      if (e instanceof UserError) {
        return Response.json({ error: e.message }, { status: e.status });
      }
      if (e instanceof GraphError) {
        return Response.json(
          { error: `Instagram: ${e.message}` },
          { status: 502 },
        );
      }
      throw e;
    }
  }

  // worker.js has already checked the key.
  async route(request) {
    const { pathname } = new URL(request.url);
    const [, area, name] = pathname.split('/');
    const route = `${request.method} ${area}/${name ?? ''}`;
    if (area === 'v') return serveFile(this.core, request, name ?? '');
    if (route === 'GET api/overview') return Response.json(this.core.overview());
    if (route === 'POST api/files') {
      return Response.json(
        await this.core.saveFile(
          request.headers.get('content-type'),
          request.body,
        ),
      );
    }
    if (request.method !== 'POST') throw new UserError('Bulunamadı', 404);
    const body = await request.json().catch(() => null);
    if (!body || typeof body !== 'object') throw new UserError('Geçersiz istek');
    if (pathname === '/api/connect') {
      return Response.json(await this.core.connect(body.token));
    }
    if (pathname === '/api/disconnect') {
      await this.core.disconnect(body.account);
    } else if (pathname === '/api/posts') {
      return Response.json(await this.core.plan(body));
    } else if (pathname.startsWith('/api/post/')) {
      const id = pathname.split('/')[3];
      const verb = pathname.split('/')[4];
      if (verb === 'edit') await this.core.edit(id, body);
      else if (verb === 'cancel') await this.core.cancel(id);
      else throw new UserError('Bulunamadı', 404);
    } else {
      throw new UserError('Bulunamadı', 404);
    }
    return Response.json({ ok: true });
  }
}
