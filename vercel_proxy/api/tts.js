import { processTtsRequest } from '../lib/tts_proxy.js';

export default async function handler(req, res) {
  const result = await processTtsRequest({
    method: req.method,
    authHeader: req.headers?.authorization || req.headers?.Authorization || '',
    body: req.body,
    env: process.env,
  });

  Object.entries(result.headers || {}).forEach(([k, v]) => res.setHeader(k, v));
  res.setHeader('Cache-Control', 'no-store');

  if (result.body === null) {
    return res.status(result.status).end();
  }
  if (result.isBinary) {
    return res.status(result.status).send(result.body);
  }
  return res.status(result.status).json(result.body);
}
