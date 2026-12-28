import test from 'node:test';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import {
  processChatRequest,
  resetInternalCachesForTest,
} from '../lib/groq_proxy.js';

function base64UrlEncode(input) {
  const buf = Buffer.isBuffer(input) ? input : Buffer.from(input, 'utf8');
  return buf
    .toString('base64')
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/g, '');
}

function createSignedJwt({ privateKey, kid, payload }) {
  const header = { alg: 'RS256', typ: 'JWT', kid };
  const headerB64 = base64UrlEncode(JSON.stringify(header));
  const payloadB64 = base64UrlEncode(JSON.stringify(payload));
  const signingInput = `${headerB64}.${payloadB64}`;
  const signature = crypto.sign(
    'RSA-SHA256',
    Buffer.from(signingInput, 'utf8'),
    privateKey,
  );
  return `${signingInput}.${base64UrlEncode(signature)}`;
}

const { publicKey, privateKey } = crypto.generateKeyPairSync('rsa', {
  modulusLength: 2048,
});
const publicJwk = {
  ...publicKey.export({ format: 'jwk' }),
  kid: 'vercel-test-kid-1',
  alg: 'RS256',
  use: 'sig',
};

const baseEnv = {
  FIREBASE_PROJECT_ID: 'mefolio-web',
  GROQ_API_KEY: 'gsk_test_secret_vercel',
  GROQ_DEFAULT_MODEL: 'openai/gpt-oss-20b',
  RATE_LIMIT_PER_MINUTE: '2',
  MAX_MESSAGES: '10',
  MAX_TOTAL_CHARS: '2000',
};

function makeFetchMock({ groqStatus = 200 } = {}) {
  return async (url) => {
    const urlStr = String(url);
    if (urlStr.includes('googleapis.com/service_accounts/v1/jwk')) {
      return new Response(JSON.stringify({ keys: [publicJwk] }), {
        status: 200,
        headers: {
          'Content-Type': 'application/json',
          'Cache-Control': 'public, max-age=3600',
        },
      });
    }
    if (urlStr === 'https://api.groq.com/openai/v1/chat/completions') {
      return new Response(
        JSON.stringify({
          model: 'openai/gpt-oss-20b',
          choices: [{ message: { content: 'Total pengeluaranmu Rp 2.603.000.' } }],
        }),
        { status: groqStatus, headers: { 'Content-Type': 'application/json' } },
      );
    }
    throw new Error(`Unexpected URL: ${urlStr}`);
  };
}

function validToken(overrides = {}) {
  const nowSec = Math.floor(Date.now() / 1000);
  return createSignedJwt({
    privateKey,
    kid: 'vercel-test-kid-1',
    payload: {
      aud: 'mefolio-web',
      iss: 'https://securetoken.google.com/mefolio-web',
      sub: 'uid_fanes_vercel',
      iat: nowSec - 10,
      exp: nowSec + 3600,
      ...overrides,
    },
  });
}

test.beforeEach(() => resetInternalCachesForTest());

test('rejects missing or forged Firebase token with 401', async () => {
  const res = await processChatRequest({
    method: 'POST',
    authHeader: '',
    body: { messages: [{ role: 'user', content: 'halo' }] },
    env: baseEnv,
    fetchImpl: makeFetchMock(),
  });
  assert.equal(res.status, 401);
});

test('verifies RS256 Firebase JWT and returns Groq reply', async () => {
  const res = await processChatRequest({
    method: 'POST',
    authHeader: `Bearer ${validToken()}`,
    body: { messages: [{ role: 'user', content: 'Berapa pengeluaranku?' }] },
    env: baseEnv,
    fetchImpl: makeFetchMock(),
  });
  assert.equal(res.status, 200);
  assert.equal(res.body.reply, 'Total pengeluaranmu Rp 2.603.000.');
  assert.equal(res.body.model, 'openai/gpt-oss-20b');
});

test('enforces per-UID rate limit and returns 503 if GROQ_API_KEY missing', async () => {
  const fetchImpl = makeFetchMock();
  const token = validToken({ sub: 'uid_rate_limit' });
  const nowMs = Date.now();

  assert.equal(
    (
      await processChatRequest({
        method: 'POST',
        authHeader: `Bearer ${token}`,
        body: { messages: [{ role: 'user', content: '1' }] },
        env: baseEnv,
        fetchImpl,
        nowMs,
      })
    ).status,
    200,
  );
  assert.equal(
    (
      await processChatRequest({
        method: 'POST',
        authHeader: `Bearer ${token}`,
        body: { messages: [{ role: 'user', content: '2' }] },
        env: baseEnv,
        fetchImpl,
        nowMs: nowMs + 500,
      })
    ).status,
    200,
  );
  assert.equal(
    (
      await processChatRequest({
        method: 'POST',
        authHeader: `Bearer ${token}`,
        body: { messages: [{ role: 'user', content: '3' }] },
        env: baseEnv,
        fetchImpl,
        nowMs: nowMs + 1000,
      })
    ).status,
    429,
  );

  const misconfigured = await processChatRequest({
    method: 'POST',
    authHeader: `Bearer ${token}`,
    body: { messages: [{ role: 'user', content: 'hi' }] },
    env: { ...baseEnv, GROQ_API_KEY: '' },
    fetchImpl,
  });
  assert.equal(misconfigured.status, 503);
});
