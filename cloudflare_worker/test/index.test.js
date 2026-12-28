import test from 'node:test';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import {
  handleRequest,
  resetInternalCachesForTest,
} from '../src/index.js';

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
  kid: 'test-firebase-kid-1',
  alg: 'RS256',
  use: 'sig',
};

const baseEnv = {
  FIREBASE_PROJECT_ID: 'mefolio-web',
  GROQ_API_KEY: 'gsk_test_secret_do_not_leak',
  GROQ_DEFAULT_MODEL: 'openai/gpt-oss-20b',
  RATE_LIMIT_PER_MINUTE: '3',
  MAX_MESSAGES: '10',
  MAX_TOTAL_CHARS: '2000',
};

function makeFetchMock({ groqStatus = 200, groqBody = null, onGroqCall = null } = {}) {
  return async (url, init) => {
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
      if (onGroqCall) onGroqCall(init);
      const bodyObj = groqBody ?? {
        model: 'openai/gpt-oss-20b',
        choices: [
          {
            message: {
              role: 'assistant',
              content: 'Halo! Pengeluaranmu bulan ini masih aman.',
            },
          },
        ],
        usage: { prompt_tokens: 40, completion_tokens: 12, total_tokens: 52 },
      };
      return new Response(JSON.stringify(bodyObj), {
        status: groqStatus,
        headers: { 'Content-Type': 'application/json' },
      });
    }
    throw new Error(`Unexpected fetch URL: ${urlStr}`);
  };
}

function validToken(overrides = {}) {
  const nowSec = Math.floor(Date.now() / 1000);
  return createSignedJwt({
    privateKey,
    kid: 'test-firebase-kid-1',
    payload: {
      aud: 'mefolio-web',
      iss: 'https://securetoken.google.com/mefolio-web',
      sub: 'uid_fanes_123',
      iat: nowSec - 10,
      exp: nowSec + 3600,
      ...overrides,
    },
  });
}

test.beforeEach(() => {
  resetInternalCachesForTest();
});

test('GET /health returns ok without leaking secrets', async () => {
  const req = new Request('https://proxy.example.workers.dev/health');
  const res = await handleRequest(req, baseEnv);
  assert.equal(res.status, 200);
  const json = await res.json();
  assert.equal(json.status, 'ok');
  assert.equal(json.defaultModel, 'openai/gpt-oss-20b');
  assert.equal(JSON.stringify(json).includes('gsk_test_secret'), false);
});

test('POST /v1/chat rejects missing, expired, or wrong-audience Firebase JWT with 401', async () => {
  const fetchImpl = makeFetchMock();

  // Missing token
  const resMissing = await handleRequest(
    new Request('https://proxy.example.workers.dev/v1/chat', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ messages: [{ role: 'user', content: 'Halo' }] }),
    }),
    baseEnv,
    { fetchImpl },
  );
  assert.equal(resMissing.status, 401);

  // Wrong project audience
  const wrongAudToken = validToken({ aud: 'other-project' });
  const resWrongAud = await handleRequest(
    new Request('https://proxy.example.workers.dev/v1/chat', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${wrongAudToken}`,
      },
      body: JSON.stringify({ messages: [{ role: 'user', content: 'Halo' }] }),
    }),
    baseEnv,
    { fetchImpl },
  );
  assert.equal(resWrongAud.status, 401);

  // Expired token
  const expiredToken = validToken({ exp: Math.floor(Date.now() / 1000) - 60 });
  const resExpired = await handleRequest(
    new Request('https://proxy.example.workers.dev/v1/chat', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${expiredToken}`,
      },
      body: JSON.stringify({ messages: [{ role: 'user', content: 'Halo' }] }),
    }),
    baseEnv,
    { fetchImpl },
  );
  assert.equal(resExpired.status, 401);
});

test('POST /v1/chat verifies RS256 Firebase JWT and forwards to Groq with server secret', async () => {
  let capturedHeaders;
  let capturedBody;
  const fetchImpl = makeFetchMock({
    onGroqCall: (init) => {
      capturedHeaders = init.headers;
      capturedBody = JSON.parse(init.body);
    },
  });

  const token = validToken();
  const res = await handleRequest(
    new Request('https://proxy.example.workers.dev/v1/chat', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        model: 'openai/gpt-oss-20b',
        messages: [
          { role: 'system', content: 'Kamu adalah CuanAI.' },
          { role: 'user', content: 'Berapa pengeluaranku bulan ini?' },
        ],
      }),
    }),
    baseEnv,
    { fetchImpl },
  );

  assert.equal(res.status, 200);
  const data = await res.json();
  assert.equal(data.reply, 'Halo! Pengeluaranmu bulan ini masih aman.');
  assert.equal(data.model, 'openai/gpt-oss-20b');
  assert.equal(capturedHeaders.Authorization, 'Bearer gsk_test_secret_do_not_leak');
  assert.equal(capturedBody.model, 'openai/gpt-oss-20b');
  assert.equal(capturedBody.messages.length, 2);
});

test('POST /v1/chat enforces per-UID sliding-window rate limit', async () => {
  const fetchImpl = makeFetchMock();
  const token = validToken({ sub: 'uid_burst_user' });
  const nowMs = Date.now();

  for (let i = 0; i < 3; i++) {
    const okRes = await handleRequest(
      new Request('https://proxy.example.workers.dev/v1/chat', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify({ messages: [{ role: 'user', content: `Hi ${i}` }] }),
      }),
      baseEnv,
      { fetchImpl, nowMs: nowMs + i * 1000 },
    );
    assert.equal(okRes.status, 200);
  }

  const limitedRes = await handleRequest(
    new Request('https://proxy.example.workers.dev/v1/chat', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({ messages: [{ role: 'user', content: 'Hi 4' }] }),
    }),
    baseEnv,
    { fetchImpl, nowMs: nowMs + 4000 },
  );
  assert.equal(limitedRes.status, 429);
  assert.ok(limitedRes.headers.get('Retry-After'));
});

test('POST /v1/chat validates payload and propagates Groq 429 cleanly', async () => {
  const token = validToken({ sub: 'uid_validation_user' });

  // Invalid role -> 400
  const badRoleRes = await handleRequest(
    new Request('https://proxy.example.workers.dev/v1/chat', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({ messages: [{ role: 'tool', content: 'hack' }] }),
    }),
    baseEnv,
    { fetchImpl: makeFetchMock() },
  );
  assert.equal(badRoleRes.status, 400);

  // Upstream Groq 429 -> 429
  const groq429Res = await handleRequest(
    new Request('https://proxy.example.workers.dev/v1/chat', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({ messages: [{ role: 'user', content: 'Halo' }] }),
    }),
    baseEnv,
    { fetchImpl: makeFetchMock({ groqStatus: 429, groqBody: { error: 'rate_limit' } }) },
  );
  assert.equal(groq429Res.status, 429);

  // Missing GROQ_API_KEY -> 503
  const missingKeyRes = await handleRequest(
    new Request('https://proxy.example.workers.dev/v1/chat', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({ messages: [{ role: 'user', content: 'Halo' }] }),
    }),
    { ...baseEnv, GROQ_API_KEY: '' },
    { fetchImpl: makeFetchMock() },
  );
  assert.equal(missingKeyRes.status, 503);
});
