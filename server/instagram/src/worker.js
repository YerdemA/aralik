import panel from './panel.html';
import { ownerOnly, roleOf } from './auth.js';

export { Publisher } from './publisher.js';

export default {
  async fetch(request, env) {
    const { pathname } = new URL(request.url);
    const publisher = () => env.PUBLISHER.get(env.PUBLISHER.idFromName('main'));
    const read = request.method === 'GET' || request.method === 'HEAD';

    if (pathname === '/' && read) {
      return new Response(panel, {
        headers: {
          'content-type': 'text/html; charset=utf-8',
          'content-security-policy':
            "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
          'referrer-policy': 'no-referrer',
          'x-robots-tag': 'noindex',
        },
      });
    }
    if (pathname.startsWith('/v/') && read) return publisher().fetch(request);
    if (pathname.startsWith('/api/')) {
      const role = await roleOf(request, env);
      if (!role) return Response.json({ error: 'Anahtar yanlış' }, { status: 401 });
      if (ownerOnly(pathname) && role !== 'owner') {
        return Response.json(
          { error: 'Bunu yalnızca hesap sahibi yapabilir' },
          { status: 403 },
        );
      }
      return publisher().fetch(request);
    }
    return new Response('Not found', { status: 404 });
  },
};
