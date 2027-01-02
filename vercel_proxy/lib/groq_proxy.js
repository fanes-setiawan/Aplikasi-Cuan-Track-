const FIREBASE_JWKS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
const GROQ_CHAT_COMPLETIONS_URL =
  'https://api.groq.com/openai/v1/chat/completions';
const ALLOWED_ROLES = new Set(['system', 'user', 'assistant']);
const MODEL_PATTERN = /^[a-zA-Z0-9._/-]{3,80}$/;

const jwksCache = {
  keys: null,
  expiresAt: 0,
};

// Best-effort isolate-local sliding-window rate limiter (zero extra cost).
const rateLimitBuckets = new Map();

export function corsHeaders() {
  return {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
  };
}

function base64UrlToUint8Array(input) {
  const normalized = input.replace(/-/g, '+').replace(/_/g, '/');
  const padded = normalized + '='.repeat((4 - (normalized.length % 4)) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

function decodeBase64UrlJson(segment) {
  const bytes = base64UrlToUint8Array(segment);
  const text = new TextDecoder().decode(bytes);
  return JSON.parse(text);
}

function parseMaxAgeSeconds(cacheControlHeader) {
  if (!cacheControlHeader) return 3600;
  const match = /max-age=(\d+)/i.exec(cacheControlHeader);
  if (!match) return 3600;
  const seconds = Number.parseInt(match[1], 10);
  return Number.isFinite(seconds) && seconds > 60 ? seconds : 3600;
}

async function getFirebaseJwks(fetchImpl, nowMs) {
  if (jwksCache.keys && nowMs < jwksCache.expiresAt) {
    return jwksCache.keys;
  }

  const response = await fetchImpl(FIREBASE_JWKS_URL, {
    method: 'GET',
    headers: { Accept: 'application/json' },
  });
  if (!response.ok) {
    throw new Error('Failed to fetch Firebase public keys');
  }

  const data = await response.json();
  if (!data || !Array.isArray(data.keys)) {
    throw new Error('Invalid Firebase JWKS payload');
  }

  const ttlSeconds = parseMaxAgeSeconds(response.headers?.get?.('cache-control'));
  jwksCache.keys = data.keys;
  jwksCache.expiresAt = nowMs + ttlSeconds * 1000;
  return data.keys;
}

/**
 * Verifies a Firebase Auth ID Token (RS256 JWT) using Google's official JWKS.
 * Never logs the token value.
 */
export async function verifyFirebaseIdToken(
  token,
  projectId,
  { fetchImpl = fetch, nowMs = Date.now() } = {},
) {
  if (!token || typeof token !== 'string') {
    return { valid: false, reason: 'missing_token' };
  }

  const parts = token.split('.');
  if (parts.length !== 3) {
    return { valid: false, reason: 'malformed_token' };
  }

  let header;
  let payload;
  try {
    header = decodeBase64UrlJson(parts[0]);
    payload = decodeBase64UrlJson(parts[1]);
  } catch {
    return { valid: false, reason: 'invalid_encoding' };
  }

  if (header?.alg !== 'RS256' || typeof header?.kid !== 'string' || !header.kid) {
    return { valid: false, reason: 'unsupported_alg_or_kid' };
  }

  const nowSec = Math.floor(nowMs / 1000);
  const expectedIssuer = `https://securetoken.google.com/${projectId}`;

  if (payload?.aud !== projectId) {
    return { valid: false, reason: 'invalid_audience' };
  }
  if (payload?.iss !== expectedIssuer) {
    return { valid: false, reason: 'invalid_issuer' };
  }
  if (typeof payload?.sub !== 'string' || payload.sub.length === 0 || payload.sub.length > 128) {
    return { valid: false, reason: 'invalid_subject' };
  }
  if (typeof payload?.exp !== 'number' || payload.exp <= nowSec) {
    return { valid: false, reason: 'token_expired' };
  }
  if (typeof payload?.iat !== 'number' || payload.iat > nowSec + 300) {
    return { valid: false, reason: 'invalid_iat' };
  }
  if (
    payload?.auth_time !== undefined &&
    (typeof payload.auth_time !== 'number' || payload.auth_time > nowSec + 300)
  ) {
    return { valid: false, reason: 'invalid_auth_time' };
  }

  let keys;
  try {
    keys = await getFirebaseJwks(fetchImpl, nowMs);
  } catch {
    return { valid: false, reason: 'jwks_unavailable' };
  }

  let jwk = keys.find((k) => k.kid === header.kid);
  if (!jwk) {
    jwksCache.keys = null;
    jwksCache.expiresAt = 0;
    try {
      keys = await getFirebaseJwks(fetchImpl, nowMs);
      jwk = keys.find((k) => k.kid === header.kid);
    } catch {
      return { valid: false, reason: 'jwks_unavailable' };
    }
  }

  if (!jwk) {
    return { valid: false, reason: 'unknown_kid' };
  }

  try {
    const cryptoKey = await crypto.subtle.importKey(
      'jwk',
      jwk,
      { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
      false,
      ['verify'],
    );
    const signingInput = new TextEncoder().encode(`${parts[0]}.${parts[1]}`);
    const signature = base64UrlToUint8Array(parts[2]);
    const isVerified = await crypto.subtle.verify(
      'RSASSA-PKCS1-v1_5',
      cryptoKey,
      signature,
      signingInput,
    );
    if (!isVerified) {
      return { valid: false, reason: 'invalid_signature' };
    }
    return { valid: true, uid: payload.sub };
  } catch {
    return { valid: false, reason: 'verification_error' };
  }
}

export function checkRateLimit(uid, limitPerMinute, nowMs = Date.now()) {
  const windowMs = 60_000;
  const cutoff = nowMs - windowMs;
  const existing = rateLimitBuckets.get(uid) || [];
  const recent = existing.filter((ts) => ts > cutoff);

  if (recent.length >= limitPerMinute) {
    const oldest = recent[0];
    const retryAfterSec = Math.max(1, Math.ceil((oldest + windowMs - nowMs) / 1000));
    rateLimitBuckets.set(uid, recent);
    return { allowed: false, retryAfterSec };
  }

  recent.push(nowMs);
  rateLimitBuckets.set(uid, recent);

  if (rateLimitBuckets.size > 1000) {
    for (const [key, timestamps] of rateLimitBuckets.entries()) {
      const active = timestamps.filter((ts) => ts > cutoff);
      if (active.length === 0) {
        rateLimitBuckets.delete(key);
      } else {
        rateLimitBuckets.set(key, active);
      }
    }
  }

  return { allowed: true, retryAfterSec: 0 };
}

export function resetInternalCachesForTest() {
  jwksCache.keys = null;
  jwksCache.expiresAt = 0;
  rateLimitBuckets.clear();
}

export async function processChatRequest({
  method,
  authHeader,
  body,
  env = process.env,
  fetchImpl = fetch,
  nowMs = Date.now(),
}) {
  if (method === 'OPTIONS') {
    return { status: 204, headers: corsHeaders(), body: null };
  }

  if (method !== 'POST') {
    return {
      status: 405,
      headers: corsHeaders(),
      body: { error: 'method_not_allowed', message: 'Gunakan POST.' },
    };
  }

  const projectId = (env.FIREBASE_PROJECT_ID || 'mefolio-web').trim();
  const defaultModel = (env.GROQ_DEFAULT_MODEL || 'openai/gpt-oss-20b').trim();
  const groqApiKey = (env.GROQ_API_KEY || '').trim();

  if (!groqApiKey) {
    return {
      status: 503,
      headers: corsHeaders(),
      body: {
        error: 'misconfigured',
        message: 'Layanan CuanAI belum dikonfigurasi di server.',
      },
    };
  }

  // 1. Verify Firebase Auth ID Token
  const bearerMatch = /^Bearer\s+(.+)$/i.exec((authHeader || '').trim());
  const idToken = bearerMatch ? bearerMatch[1].trim() : '';

  const verification = await verifyFirebaseIdToken(idToken, projectId, {
    fetchImpl,
    nowMs,
  });
  if (!verification.valid) {
    return {
      status: 401,
      headers: corsHeaders(),
      body: {
        error: 'unauthorized',
        message: 'Sesi akun tidak valid atau kedaluwarsa. Silakan login ulang.',
      },
    };
  }

  // 2. Per-UID Rate Limiting
  const rateLimitPerMinute = Math.max(
    1,
    Number.parseInt(String(env.RATE_LIMIT_PER_MINUTE || '10'), 10) || 10,
  );
  const rateCheck = checkRateLimit(verification.uid, rateLimitPerMinute, nowMs);
  if (!rateCheck.allowed) {
    return {
      status: 429,
      headers: { ...corsHeaders(), 'Retry-After': String(rateCheck.retryAfterSec) },
      body: {
        error: 'rate_limited',
        message: 'Terlalu banyak permintaan dalam 1 menit. Tunggu sebentar ya.',
        retryAfter: rateCheck.retryAfterSec,
      },
    };
  }

  // 3. Validate JSON payload
  let parsedBody = body;
  if (typeof parsedBody === 'string') {
    try {
      parsedBody = JSON.parse(parsedBody);
    } catch {
      return {
        status: 400,
        headers: corsHeaders(),
        body: { error: 'bad_request', message: 'Format payload JSON tidak valid.' },
      };
    }
  }

  const maxMessages = Math.max(
    2,
    Number.parseInt(String(env.MAX_MESSAGES || '20'), 10) || 20,
  );
  const maxTotalChars = Math.max(
    1000,
    Number.parseInt(String(env.MAX_TOTAL_CHARS || '16000'), 10) || 16000,
  );

  if (!parsedBody || !Array.isArray(parsedBody.messages) || parsedBody.messages.length === 0) {
    return {
      status: 400,
      headers: corsHeaders(),
      body: { error: 'bad_request', message: 'Daftar pesan tidak boleh kosong.' },
    };
  }

  if (parsedBody.messages.length > maxMessages) {
    return {
      status: 400,
      headers: corsHeaders(),
      body: {
        error: 'bad_request',
        message: `Jumlah pesan melebihi batas maksimum (${maxMessages}).`,
      },
    };
  }

  const sanitizedMessages = [];
  let totalChars = 0;
  for (const item of parsedBody.messages) {
    if (!item || typeof item !== 'object') {
      return {
        status: 400,
        headers: corsHeaders(),
        body: { error: 'bad_request', message: 'Format item pesan tidak valid.' },
      };
    }
    const role = typeof item.role === 'string' ? item.role.trim() : '';
    const content = typeof item.content === 'string' ? item.content.trim() : '';
    if (!ALLOWED_ROLES.has(role) || content.length === 0) {
      return {
        status: 400,
        headers: corsHeaders(),
        body: { error: 'bad_request', message: 'Role atau isi pesan tidak valid.' },
      };
    }
    totalChars += content.length;
    if (totalChars > maxTotalChars) {
      return {
        status: 400,
        headers: corsHeaders(),
        body: {
          error: 'bad_request',
          message: 'Panjang total percakapan melebihi batas yang diizinkan.',
        },
      };
    }
    sanitizedMessages.push({ role, content });
  }

  const requestedModel =
    typeof parsedBody.model === 'string' && parsedBody.model.trim().length > 0
      ? parsedBody.model.trim()
      : defaultModel;
  const model = MODEL_PATTERN.test(requestedModel) ? requestedModel : defaultModel;

  const rawTemp = Number(parsedBody.temperature);
  const temperature = Number.isFinite(rawTemp)
    ? Math.min(1.2, Math.max(0.0, rawTemp))
    : 0.5;

  const rawMaxTokens = Number.parseInt(String(parsedBody.max_tokens ?? '1600'), 10);
  const clampedMaxTokens = Number.isFinite(rawMaxTokens)
    ? Math.min(2048, Math.max(64, rawMaxTokens))
    : 1600;
  // Reasoning models (e.g. openai/gpt-oss-20b) consume completion tokens for
  // internal chain-of-thought before emitting the visible reply, so ensure a
  // generous floor to prevent mid-sentence truncation.
  const isReasoningModel = model.startsWith('openai/gpt-oss');
  const maxTokens = isReasoningModel
    ? Math.max(1600, clampedMaxTokens)
    : clampedMaxTokens;

  // 4. Forward to Groq OpenAI-compatible Chat Completions API
  let groqResponse;
  try {
    groqResponse = await fetchImpl(GROQ_CHAT_COMPLETIONS_URL, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${groqApiKey}`,
      },
      body: JSON.stringify({
        model,
        messages: sanitizedMessages,
        temperature,
        max_tokens: maxTokens,
      }),
    });
  } catch {
    return {
      status: 504,
      headers: corsHeaders(),
      body: {
        error: 'upstream_network_error',
        message: 'Gagal menghubungi layanan AI. Coba beberapa saat lagi.',
      },
    };
  }

  if (groqResponse.status === 429) {
    const retryAfter = groqResponse.headers?.get?.('retry-after') || '15';
    return {
      status: 429,
      headers: { ...corsHeaders(), 'Retry-After': retryAfter },
      body: {
        error: 'rate_limited',
        message: 'Batas permintaan Groq tercapai sementara. Coba lagi sebentar lagi.',
      },
    };
  }

  if (!groqResponse.ok) {
    return {
      status: 502,
      headers: corsHeaders(),
      body: {
        error: 'upstream_error',
        message: 'Layanan AI sedang mengalami gangguan sementara.',
      },
    };
  }

  let groqData;
  try {
    groqData = await groqResponse.json();
  } catch {
    return {
      status: 502,
      headers: corsHeaders(),
      body: {
        error: 'invalid_upstream_response',
        message: 'Respons dari layanan AI tidak dapat dibaca.',
      },
    };
  }

  const reply = groqData?.choices?.[0]?.message?.content;
  if (typeof reply !== 'string' || reply.trim().length === 0) {
    return {
      status: 502,
      headers: corsHeaders(),
      body: {
        error: 'empty_reply',
        message: 'Layanan AI tidak mengembalikan jawaban.',
      },
    };
  }

  return {
    status: 200,
    headers: corsHeaders(),
    body: {
      reply: reply.trim(),
      model: groqData?.model || model,
      usage: groqData?.usage || null,
    },
  };
}
