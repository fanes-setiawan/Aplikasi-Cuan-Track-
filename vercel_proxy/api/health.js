import { corsHeaders } from '../lib/groq_proxy.js';

export default function handler(req, res) {
  const headers = corsHeaders();
  Object.entries(headers).forEach(([k, v]) => res.setHeader(k, v));
  res.setHeader('Cache-Control', 'no-store');

  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }

  const defaultModel = (
    process.env.GROQ_DEFAULT_MODEL || 'openai/gpt-oss-20b'
  ).trim();
  const ttsConfigured = Boolean((process.env.GEMINI_API_KEY || '').trim());

  return res.status(200).json({
    status: 'ok',
    service: 'cuan-track-groq-proxy',
    platform: 'vercel',
    defaultModel,
    ttsConfigured,
  });
}
