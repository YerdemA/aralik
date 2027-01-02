// Serves a stored video or cover to Instagram. The address is a random
// 128-bit name, so only who was given it can open it.

const TYPES = { mp4: 'video/mp4', jpg: 'image/jpeg' };

export function serveFile(core, request, name) {
  const [, id, ext] = /^([0-9a-f]{32})\.(mp4|jpg)$/.exec(name) ?? [];
  const file = id && core.file(id, TYPES[ext]);
  if (!file) return new Response('Not found', { status: 404 });

  let from = 0;
  let to = file.size - 1;
  let status = 200;
  const headers = {
    'content-type': file.type,
    'accept-ranges': 'bytes',
    'cache-control': 'private, no-store',
    'x-robots-tag': 'noindex',
  };
  const range = /^bytes=(\d*)-(\d*)$/.exec(request.headers.get('range') ?? '');
  if (range && (range[1] || range[2])) {
    if (range[1]) {
      from = Number(range[1]);
      if (range[2]) to = Math.min(to, Number(range[2]));
    } else {
      from = Math.max(0, file.size - Number(range[2]));
    }
    if (from > to) {
      return new Response(null, {
        status: 416,
        headers: { 'content-range': `bytes */${file.size}` },
      });
    }
    status = 206;
    headers['content-range'] = `bytes ${from}-${to}/${file.size}`;
  }
  headers['content-length'] = String(to - from + 1);
  if (request.method === 'HEAD') return new Response(null, { status, headers });

  const parts = core.read(id, from, to);
  const body = new ReadableStream({
    pull(controller) {
      const { value, done } = parts.next();
      if (done) controller.close();
      else controller.enqueue(value);
    },
  });
  return new Response(body, { status, headers });
}
