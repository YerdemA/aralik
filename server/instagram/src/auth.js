// Two keys: the owner's (panel) and the planner's (tools/instagram.py).
// Only the owner can connect or remove an Instagram account.

const MIN_KEY = 32;

async function same(a, b) {
  const hash = async (text) =>
    new Uint8Array(
      await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text)),
    );
  const [x, y] = await Promise.all([hash(a), hash(b)]);
  let diff = 0;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i];
  return diff === 0;
}

export async function roleOf(request, env) {
  const given = /^Bearer (.+)$/.exec(
    request.headers.get('authorization') ?? '',
  )?.[1];
  if (!given) return null;
  for (const [role, key] of [
    ['owner', env.OWNER_KEY],
    ['planner', env.PLANNER_KEY],
  ]) {
    if (key?.length >= MIN_KEY && (await same(given, key))) return role;
  }
  return null;
}

export const ownerOnly = (pathname) =>
  pathname === '/api/connect' || pathname === '/api/disconnect';
