# Cuan Track — Groq Proxy (Cloudflare Workers Free Tier)

Proxy backend 100% gratis (kuota gratis **100.000 request/hari**, tanpa kartu kredit dan tanpa perlu upgrade Firebase Blaze Plan) untuk mengamankan `GROQ_API_KEY` dan memverifikasi **Firebase Auth ID Token** dari project `mefolio-web`.

## Fitur Keamanan
- `GROQ_API_KEY` disimpan terenkripsi sebagai **Cloudflare Worker Secret** (tidak pernah masuk APK Flutter atau git).
- Verifikasi penuh JWT RS256 **Firebase ID Token** terhadap kunci publik resmi Google (`aud = mefolio-web`, `iss`, `exp`, `sub`).
- Validasi panjang & format pesan serta *sliding-window rate limiting* per `uid` (default `10 req/menit`, bersifat best-effort per edge isolate).

## Langkah Deploy (Sekali Saja — ~3 Menit)
1. Masuk ke folder worker:
   ```bash
   cd cloudflare_worker
   npm install
   ```
2. Login ke akun Cloudflare gratis (tanpa kartu kredit):
   ```bash
   npx wrangler login
   ```
3. Simpan API key Groq sebagai secret terenkripsi (tempel key saat diminta prompt):
   ```bash
   npx wrangler secret put GROQ_API_KEY
   ```
4. Deploy Worker:
   ```bash
   npx wrangler deploy
   ```
   Catat URL hasil deploy, contoh:
   `https://cuan-track-groq-proxy.<subdomain-anda>.workers.dev`
5. Buka **Firebase Console → Project `mefolio-web` → Remote Config**, lalu tambahkan/perbarui parameter:
   - `groq_proxy_url` = `https://cuan-track-groq-proxy.<subdomain-anda>.workers.dev/v1/chat`
   - `groq_ai_model` = `openai/gpt-oss-20b` *(opsional, default sudah `openai/gpt-oss-20b`)*
   Klik **Publish changes** — aplikasi Flutter akan otomatis memakai endpoint Groq tersebut tanpa perlu rebuild APK.

## Uji Lokal Worker
```bash
cd cloudflare_worker
node --test test/index.test.js
```
