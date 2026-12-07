// AdMob rewarded ads: server-side verification (SSV). When a player has
// watched a rewarded ad to the end, Google calls
//   GET /v1/reward?ad_network=…&…&custom_data=rename&…&user_id=ID&signature=…&key_id=…
// The query up to "&signature=" is signed with ECDSA P-256 / SHA-256 by one
// of Google's keys (published at VERIFIER_KEYS_URL). A valid call for
// custom_data "rename" lifts the player's rename wait (RENAME_DAYS): the
// app offers "watch an ad, change your name now" (lib/widgets/reward_button.dart).
//
// The rewarded ad unit in AdMob carries this URL as its SSV callback.

export const VERIFIER_KEYS_URL =
  'https://www.gstatic.com/admob/reward/verifier-keys.json';

/** How old a callback may be (its own `timestamp`, ms). */
export const REWARD_MAX_AGE_MS = 24 * 60 * 60 * 1000;

const KEYS_TTL_MS = 12 * 60 * 60 * 1000;
let keyCache = null; // { at, keys: Map<keyId, CryptoKey> }

/** Forgets the fetched keys (tests). */
export function resetRewardKeys() {
  keyCache = null;
}

function base64ToBytes(text) {
  const b64 = text.replace(/-/g, '+').replace(/_/g, '/');
  const padded = b64 + '='.repeat((4 - (b64.length % 4)) % 4);
  return Uint8Array.from(atob(padded), (c) => c.charCodeAt(0));
}

/**
 * The signed part and the signature of a callback's query string (without
 * the leading "?"), or null when it has none. Google puts signature and
 * key_id last.
 */
export function splitCallback(query) {
  const at = query.indexOf('&signature=');
  if (at < 0) return null;
  const message = query.slice(0, at);
  const tail = new URLSearchParams(query.slice(at + 1));
  const signature = tail.get('signature');
  const keyId = tail.get('key_id');
  if (!signature || !keyId) return null;
  return { message, signature, keyId, params: new URLSearchParams(message) };
}

/** A DER ECDSA signature (SEQUENCE of two INTEGERs) as raw r ‖ s, 64 bytes. */
export function derToRaw(der) {
  if (der[0] !== 0x30) throw new Error('not a DER sequence');
  let i = 2;
  if (der[1] & 0x80) i = 2 + (der[1] & 0x7f);
  const out = new Uint8Array(64);
  for (const half of [0, 1]) {
    if (der[i] !== 0x02) throw new Error('not a DER integer');
    let length = der[i + 1];
    let start = i + 2;
    i = start + length;
    while (length > 32 && der[start] === 0) {
      start++;
      length--;
    }
    if (length > 32) throw new Error('integer too long');
    out.set(der.subarray(start, start + length), half * 32 + (32 - length));
  }
  return out;
}

async function verifierKeys(fetchFn, now) {
  if (keyCache && now - keyCache.at < KEYS_TTL_MS) return keyCache.keys;
  const response = await fetchFn(VERIFIER_KEYS_URL);
  if (!response.ok) throw new Error(`verifier keys: ${response.status}`);
  const body = await response.json();
  const keys = new Map();
  for (const k of body.keys ?? []) {
    if (!k.base64) continue;
    keys.set(
      String(k.keyId),
      await crypto.subtle.importKey(
        'spki',
        base64ToBytes(k.base64),
        { name: 'ECDSA', namedCurve: 'P-256' },
        false,
        ['verify'],
      ),
    );
  }
  keyCache = { at: now, keys };
  return keys;
}

/**
 * The callback's parameters when Google signed it, otherwise null. A key
 * id it does not know makes it fetch the keys again once (Google rotates
 * them).
 */
export async function verifyCallback(query, fetchFn, now) {
  const parts = splitCallback(query);
  if (!parts) return null;
  let keys = await verifierKeys(fetchFn, now);
  if (!keys.has(parts.keyId)) {
    keyCache = null;
    keys = await verifierKeys(fetchFn, now);
  }
  const key = keys.get(parts.keyId);
  if (!key) return null;
  let raw;
  try {
    raw = derToRaw(base64ToBytes(parts.signature));
  } catch {
    return null;
  }
  const ok = await crypto.subtle.verify(
    { name: 'ECDSA', hash: 'SHA-256' },
    key,
    raw,
    new TextEncoder().encode(parts.message),
  );
  return ok ? parts.params : null;
}
