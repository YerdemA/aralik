// The few Instagram API calls this server makes (Instagram API with
// Instagram Login, graph.instagram.com).

export class GraphError extends Error {
  constructor(message, { code = null, status = 0 } = {}) {
    super(message);
    this.code = code;
    this.status = status;
  }
  // 190: the token expired, was revoked, or the password changed.
  get tokenDead() {
    return this.code === 190;
  }
}

export function createGraph({ base, version, fetch }) {
  async function call(method, path, params) {
    const query = new URLSearchParams(params);
    const url = `${base}/${path}`;
    let response;
    try {
      response = await (method === 'GET'
        ? fetch(`${url}?${query}`, { signal: AbortSignal.timeout(30_000) })
        : fetch(url, {
            method,
            body: query,
            signal: AbortSignal.timeout(60_000),
          }));
    } catch {
      // The cause is left out: it may hold the address, and so the token.
      throw new GraphError('Instagram yanıt vermedi');
    }
    const body = await response.json().catch(() => null);
    if (!response.ok || !body || body.error) {
      const error = body?.error;
      throw new GraphError(
        error?.error_user_msg ?? error?.message ?? `HTTP ${response.status}`,
        { code: error?.code ?? null, status: response.status },
      );
    }
    return body;
  }

  return {
    me: (token) =>
      call('GET', `${version}/me`, {
        fields: 'user_id,username,account_type',
        access_token: token,
      }),
    refresh: (token) =>
      call('GET', 'refresh_access_token', {
        grant_type: 'ig_refresh_token',
        access_token: token,
      }),
    createReel: (userId, token, { videoUrl, coverUrl, caption, ai }) =>
      call('POST', `${version}/${userId}/media`, {
        media_type: 'REELS',
        video_url: videoUrl,
        caption,
        share_to_feed: 'true',
        ...(coverUrl ? { cover_url: coverUrl } : {}),
        ...(ai ? { is_ai_generated: 'true' } : {}),
        access_token: token,
      }),
    containerStatus: (containerId, token) =>
      call('GET', `${version}/${containerId}`, {
        fields: 'status_code,status',
        access_token: token,
      }),
    publish: (userId, token, containerId) =>
      call('POST', `${version}/${userId}/media_publish`, {
        creation_id: containerId,
        access_token: token,
      }),
    permalink: (mediaId, token) =>
      call('GET', `${version}/${mediaId}`, {
        fields: 'permalink',
        access_token: token,
      }),
  };
}
