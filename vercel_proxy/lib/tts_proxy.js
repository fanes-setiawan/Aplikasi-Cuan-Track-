import { corsHeaders, verifyFirebaseIdToken } from './groq_proxy.js';

const DEFAULT_TTS_MODEL = 'gemini-2.5-flash-preview-tts';
const MODEL_PATTERN = /^[a-zA-Z0-9._-]{3,80}$/;

const TONE_CONFIG = {
  jawa_jogja: {
    voiceName: 'Puck',
    stylePrefix:
      'Bacakan pesan keuangan berikut dengan suara hangat, santai, ramah, dan akrab seperti teman dekat dari Jogja dengan intonasi alami Bahasa Indonesia-Jawa:\n\n',
  },
  indonesia_santai: {
    voiceName: 'Aoede',
    stylePrefix:
      'Bacakan pesan keuangan berikut dengan suara santai, ceria, ramah, dan bersahabat dalam Bahasa Indonesia sehari-hari:\n\n',
  },
  formal: {
    voiceName: 'Kore',
    stylePrefix:
      'Bacakan pesan keuangan berikut dengan suara sopan, jelas, tenang, dan profesional dalam Bahasa Indonesia:\n\n',
  },
};

const ALLOWED_VOICES = new Set([
  'Puck',
  'Aoede',
  'Kore',
  'Charon',
  'Fenrir',
  'Leda',
  'Orus',
  'Zephyr',
]);

// Dedicated isolate-local sliding-window limiter for TTS so voice requests
// stay bounded independently of chat requests.
const ttsRateLimitBuckets = new Map();

export function checkTtsRateLimit(uid, limitPerMinute, nowMs = Date.now()) {
  const windowMs = 60_000;
  const cutoff = nowMs - windowMs;
  const existing = ttsRateLimitBuckets.get(uid) || [];
  const recent = existing.filter((ts) => ts > cutoff);

  if (recent.length >= limitPerMinute) {
    const oldest = recent[0];
    const retryAfterSec = Math.max(
      1,
      Math.ceil((oldest + windowMs - nowMs) / 1000),
    );
    ttsRateLimitBuckets.set(uid, recent);
    return { allowed: false, retryAfterSec };
  }

  recent.push(nowMs);
  ttsRateLimitBuckets.set(uid, recent);

  if (ttsRateLimitBuckets.size > 1000) {
    for (const [key, timestamps] of ttsRateLimitBuckets.entries()) {
      const active = timestamps.filter((ts) => ts > cutoff);
      if (active.length === 0) {
        ttsRateLimitBuckets.delete(key);
      } else {
        ttsRateLimitBuckets.set(key, active);
      }
    }
  }

  return { allowed: true, retryAfterSec: 0 };
}

export function resetTtsCachesForTest() {
  ttsRateLimitBuckets.clear();
}

export function parseSampleRateFromMimeType(mimeType) {
  if (typeof mimeType !== 'string') return 24000;
  const match = /rate=(\d+)/i.exec(mimeType);
  if (!match) return 24000;
  const parsed = Number.parseInt(match[1], 10);
  return Number.isFinite(parsed) && parsed >= 8000 && parsed <= 96000
    ? parsed
    : 24000;
}

/**
 * Wraps raw 16-bit little-endian PCM mono audio into a standard 44-byte RIFF
 * WAV buffer playable natively on Android & iOS without client decoding.
 */
export function pcm16ToWavBuffer(
  pcmBytes,
  { sampleRate = 24000, numChannels = 1, bitsPerSample = 16 } = {},
) {
  const pcmBuf = Buffer.isBuffer(pcmBytes) ? pcmBytes : Buffer.from(pcmBytes);
  const byteRate = (sampleRate * numChannels * bitsPerSample) / 8;
  const blockAlign = (numChannels * bitsPerSample) / 8;
  const header = Buffer.alloc(44);

  header.write('RIFF', 0, 'ascii');
  header.writeUInt32LE(36 + pcmBuf.length, 4);
  header.write('WAVE', 8, 'ascii');
  header.write('fmt ', 12, 'ascii');
  header.writeUInt32LE(16, 16); // PCM fmt chunk size
  header.writeUInt16LE(1, 20); // AudioFormat = 1 (PCM)
  header.writeUInt16LE(numChannels, 22);
  header.writeUInt32LE(sampleRate, 24);
  header.writeUInt32LE(byteRate, 28);
  header.writeUInt16LE(blockAlign, 32);
  header.writeUInt16LE(bitsPerSample, 34);
  header.write('data', 36, 'ascii');
  header.writeUInt32LE(pcmBuf.length, 40);

  return Buffer.concat([header, pcmBuf]);
}

export function sanitizeTextForTts(rawText, maxChars = 1200) {
  if (typeof rawText !== 'string') return '';
  let text = rawText;
  // Strip embedded transaction action tag if any slipped through.
  const actionIdx = text.indexOf('[ACTION:');
  if (actionIdx !== -1) {
    text = text.slice(0, actionIdx);
  }
  text = text
    .replace(/```[\s\S]*?```/g, ' ')
    .replace(/`([^`]+)`/g, '$1')
    .replace(/\[([^\]]+)\]\([^)]+\)/g, '$1')
    .replace(/[*_~#>]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();

  if (text.length > maxChars) {
    text = text.slice(0, maxChars).trim();
  }
  return text;
}

export async function processTtsRequest({
  method,
  authHeader,
  body,
  env = process.env,
  fetchImpl = fetch,
  nowMs = Date.now(),
}) {
  if (method === 'OPTIONS') {
    return { status: 204, headers: corsHeaders(), body: null, isBinary: false };
  }

  if (method !== 'POST') {
    return {
      status: 405,
      headers: corsHeaders(),
      body: { error: 'method_not_allowed', message: 'Gunakan POST.' },
      isBinary: false,
    };
  }

  const projectId = (env.FIREBASE_PROJECT_ID || 'mefolio-web').trim();
  const geminiApiKey = (env.GEMINI_API_KEY || '').trim();
  const configuredModel = (env.GEMINI_TTS_MODEL || DEFAULT_TTS_MODEL).trim();
  const model = MODEL_PATTERN.test(configuredModel)
    ? configuredModel
    : DEFAULT_TTS_MODEL;

  if (!geminiApiKey) {
    return {
      status: 503,
      headers: corsHeaders(),
      body: {
        error: 'tts_not_configured',
        message: 'Fitur suara Asisten belum diaktifkan di server.',
      },
      isBinary: false,
    };
  }

  // 1. Verify Firebase Auth ID Token (RS256)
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
      isBinary: false,
    };
  }

  // 2. Per-UID TTS rate limiting
  const ttsLimitPerMinute = Math.max(
    1,
    Number.parseInt(String(env.TTS_RATE_LIMIT_PER_MINUTE || '6'), 10) || 6,
  );
  const rateCheck = checkTtsRateLimit(verification.uid, ttsLimitPerMinute, nowMs);
  if (!rateCheck.allowed) {
    return {
      status: 429,
      headers: {
        ...corsHeaders(),
        'Retry-After': String(rateCheck.retryAfterSec),
      },
      body: {
        error: 'rate_limited',
        message: 'Terlalu banyak permintaan suara dalam 1 menit. Tunggu sebentar ya.',
        retryAfter: rateCheck.retryAfterSec,
      },
      isBinary: false,
    };
  }

  // 3. Parse & validate payload
  let parsedBody = body;
  if (typeof parsedBody === 'string') {
    try {
      parsedBody = JSON.parse(parsedBody);
    } catch {
      return {
        status: 400,
        headers: corsHeaders(),
        body: { error: 'bad_request', message: 'Format payload JSON tidak valid.' },
        isBinary: false,
      };
    }
  }

  const maxChars = Math.max(
    100,
    Math.min(
      2000,
      Number.parseInt(String(env.TTS_MAX_CHARS || '1200'), 10) || 1200,
    ),
  );
  const rawText =
    parsedBody && typeof parsedBody.text === 'string' ? parsedBody.text : '';
  const cleanText = sanitizeTextForTts(rawText, maxChars);

  if (!cleanText) {
    return {
      status: 400,
      headers: corsHeaders(),
      body: { error: 'bad_request', message: 'Teks untuk dibacakan tidak boleh kosong.' },
      isBinary: false,
    };
  }

  const rawTone =
    parsedBody && typeof parsedBody.tone === 'string'
      ? parsedBody.tone.trim().toLowerCase()
      : 'jawa_jogja';
  const toneConfig = TONE_CONFIG[rawTone] || TONE_CONFIG.jawa_jogja;

  const requestedVoice =
    parsedBody && typeof parsedBody.voice === 'string'
      ? parsedBody.voice.trim()
      : '';
  const voiceName = ALLOWED_VOICES.has(requestedVoice)
    ? requestedVoice
    : toneConfig.voiceName;

  // 4. Call Gemini TTS REST API with x-goog-api-key header (never in URL query)
  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`;

  let geminiResponse;
  try {
    geminiResponse = await fetchImpl(endpoint, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': geminiApiKey,
      },
      body: JSON.stringify({
        contents: [
          {
            parts: [{ text: `${toneConfig.stylePrefix}${cleanText}` }],
          },
        ],
        generationConfig: {
          responseModalities: ['AUDIO'],
          speechConfig: {
            voiceConfig: {
              prebuiltVoiceConfig: {
                voiceName,
              },
            },
          },
        },
      }),
    });
  } catch {
    return {
      status: 504,
      headers: corsHeaders(),
      body: {
        error: 'upstream_network_error',
        message: 'Gagal menghubungi layanan suara AI. Coba beberapa saat lagi.',
      },
      isBinary: false,
    };
  }

  if (geminiResponse.status === 429) {
    const retryAfter = geminiResponse.headers?.get?.('retry-after') || '15';
    return {
      status: 429,
      headers: { ...corsHeaders(), 'Retry-After': retryAfter },
      body: {
        error: 'rate_limited',
        message: 'Kuota suara AI sementara penuh. Coba beberapa detik lagi ya.',
      },
      isBinary: false,
    };
  }

  if (!geminiResponse.ok) {
    return {
      status: 502,
      headers: corsHeaders(),
      body: {
        error: 'upstream_error',
        message: 'Layanan suara AI sedang mengalami gangguan sementara.',
      },
      isBinary: false,
    };
  }

  let data;
  try {
    data = await geminiResponse.json();
  } catch {
    return {
      status: 502,
      headers: corsHeaders(),
      body: {
        error: 'invalid_upstream_response',
        message: 'Respons audio dari server tidak dapat dibaca.',
      },
      isBinary: false,
    };
  }

  const parts = data?.candidates?.[0]?.content?.parts;
  const audioPart = Array.isArray(parts)
    ? parts.find((p) => p?.inlineData?.data)
    : null;

  if (!audioPart?.inlineData?.data) {
    return {
      status: 502,
      headers: corsHeaders(),
      body: {
        error: 'empty_audio',
        message: 'Layanan suara AI tidak mengembalikan audio.',
      },
      isBinary: false,
    };
  }

  const rawAudioBuffer = Buffer.from(audioPart.inlineData.data, 'base64');
  if (rawAudioBuffer.length === 0) {
    return {
      status: 502,
      headers: corsHeaders(),
      body: {
        error: 'empty_audio',
        message: 'Data audio dari layanan suara AI kosong.',
      },
      isBinary: false,
    };
  }

  const mimeType = String(audioPart.inlineData.mimeType || 'audio/L16;rate=24000');
  const isRawPcm =
    mimeType.toLowerCase().includes('audio/l16') ||
    mimeType.toLowerCase().includes('pcm');

  const finalAudio = isRawPcm
    ? pcm16ToWavBuffer(rawAudioBuffer, {
        sampleRate: parseSampleRateFromMimeType(mimeType),
      })
    : rawAudioBuffer;
  const contentType = isRawPcm ? 'audio/wav' : mimeType.split(';')[0].trim();

  return {
    status: 200,
    headers: {
      ...corsHeaders(),
      'Content-Type': contentType,
      'X-TTS-Voice': voiceName,
      'X-TTS-Model': model,
    },
    body: finalAudio,
    isBinary: true,
  };
}
