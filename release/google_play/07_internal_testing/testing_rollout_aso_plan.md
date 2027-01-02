# 07 — Rencana Internal Testing, Staged Rollout & Strategi ASO

---

## 1. Rencana Google Play Internal Testing (Wajib Sebelum Production)

> [!IMPORTANT]
> Pengujian di perangkat development memakai `AndroidDebugProvider` (debug token). **Satu-satunya cara memverifikasi `AndroidPlayIntegrityProvider` production secara sah adalah menginstall AAB Release melalui link resmi Google Play Internal Testing.**

### A. Persiapan Internal Testing
1. Pastikan **Play App Signing SHA-256 & SHA-1** (dari Google Play Console → *Setup → App signing*) sudah didaftarkan di **Firebase Console → `mefolio-web` → Project Settings → Android App (`com.fanes.cuan_track`)**.
2. Pastikan **Google Play Integrity API** sudah berstatus *Linked* di Google Play Console → *Release → App integrity*.
3. Unggah `app-release.aab` (dengan `versionCode` lebih tinggi dari rilis terakhir di Play Console) ke track **Internal testing**.
4. Tambahkan minimal 2–3 akun tester (termasuk perangkat Samsung Galaxy A16 & minimal 1 perangkat Android berbeda).
5. Install aplikasi **melalui link opt-in Google Play Store** (bukan sideload APK).

### B. Checklist Pengujian Wajib di Perangkat Asli (Build Play Store Internal)

| No | Area Pengujian | Langkah Uji | Kriteria Lulus |
| :---: | --- | --- | --- |
| 1 | **Cold Start & Splash** | Buka aplikasi pertama kali (tema Light & Dark) | Logo Connected C animasi halus, chime splash berbunyi 1x lembut, tanpa crash |
| 2 | **Autentikasi & Migrasi** | Login Email & Google Sign-In; buka akun lama | Login sukses (SHA-1 Play App Signing cocok!), saldo & transaksi `enc:v1` terbaca akurat |
| 3 | **PIN & Biometrik** | Setel/uji PIN, 5x gagal cooldown, buka dengan biometrik, background → foreground | Cooldown bekerja, biometrik membuka tanpa freeze/re-lock loop |
| 4 | **Scan Struk AI — Play Integrity (KRITIS)** | Foto struk fisik lewat kamera custom & pilih 1 struk dari galeri | **App Check Play Integrity LOLOS**, hasil AI tampil di halaman konfirmasi, **TIDAK auto-save** |
| 5 | **Share Intent (Gambar & PDF)** | Bagikan bukti transfer dari galeri/PDF ke Cuan Track | Membuka sheet konfirmasi Scan Struk AI dengan preview benar |
| 6 | **Asisten Keuangan (Groq Proxy)** | Kirim pertanyaan saldo & pengeluaran; ganti 3 gaya bicara (Jogja/Santai/Formal) | Jawaban lengkap (tidak terpotong), memakai angka transaksi asli, nama profil sesuai akun |
| 7 | **Transaksi CRUD & Laporan** | Tambah, edit, hapus transaksi; export PDF; cek Riwayat & Analitik 6 bulan | Data sinkron real-time ke Home, History, Analytics, Budget; tidak ada data korup |
| 8 | **AdMob & Navigasi** | Cek banner & interstitial di akun non-premium | **WAJIB pastikan tidak ada label "Test Ad"** pada interstitial/banner production |
| 9 | **UI & Font Scale 1.15x** | Naikkan skala font HP ke 1.15x; cek Home, Profile, Sheet Scan Struk | Zero overflow, tombol bawah tidak tertutup navigation bar |
| 10 | **Isolasi Multi-Akun** | Logout Akun A → Login Akun B | Tidak ada kebocoran transaksi, cache analytics, riwayat chat, maupun PIN |

---

## 2. Rencana Staged Rollout Production (`20% → 50% → 100%`)

| Tahap | Persentase | Durasi Minimum | Syarat Naik ke Tahap Berikutnya |
| :---: | :---: | :---: | --- |
| **Tahap 1** | **20%** | 48–72 jam | Crash-free users ≥ 99.5%, zero spike error App Check (`403`) atau Groq (`5xx`), tidak ada keluhan data hilang di ulasan |
| **Tahap 2** | **50%** | 48–72 jam | Android Vitals (Crash & ANR) tetap hijau di bawah ambang bad behavior, pemakaian kuota Gemini & Groq masih jauh di bawah batas harian/bulanan |
| **Tahap 3** | **100%** | Berkelanjutan | Seluruh metrik stabil; lanjutkan pemantauan mingguan & respon ulasan |

---

## 3. Rencana Monitoring Operasional Pasca-Rilis

1. **Android Vitals (Google Play Console):**
   - Pantau *User-perceived crash rate* (< 1.09%) dan *ANR rate* (< 0.47%), serta error spesifik per versi Android (Android 12–15).
2. **Monitoring Error & Kuota Gemini (Firebase Console & Google Cloud Console):**
   - Pantau metrik **Firebase App Check** (rasio *Verified requests* vs *Unverified/Invalid requests*).
   - Pantau **Firebase AI Logic / Generative Language API** (jumlah request, error `429`/`403`/`5xx`, latensi).
   - Aktifkan **Cloud Billing Budget Alert** di 50%, 80%, dan 100% dari batas biaya bulanan yang Anda tentukan.
3. **Monitoring Groq & Vercel Proxy:**
   - Pantau log **Vercel Dashboard (`cuan-track-groq-proxy`)** untuk status `401`, `429`, `502`, `504`, dan penggunaan *Function Invocations* Free Tier.
   - Pantau dashboard **Groq Console** untuk batas *Tokens per Minute (TPM)* / *Requests per Day (RPD)*.
   - Pertahankan backup `cloudflare_worker/` hingga Vercel terbukti stabil selama minimal 2 minggu di trafik production.

---

## 4. Strategi Evaluasi ASO & Store Listing Experiments

1. **Minggu 1–2 pasca 100% rollout (Baseline):**
   - Catat metrik awal di **Google Play Console → Grow → Store performance**: *Store listing visitors*, *Acquisitions*, *Conversion rate*, dan 10 kata kunci pencarian teratas.
2. **Minggu 3–4 (Eksperimen 1 — Ikon / Feature Graphic):**
   - Jalankan **Store Listing Experiment** (50/50) untuk menguji variasi *Feature Graphic* atau urutan Slide 1 vs Slide 2 (Dashboard vs Scan Struk AI sebagai slide pembuka).
3. **Minggu 5–6 (Eksperimen 2 — Short Description):**
   - Uji **Short Description Opsi 1** vs **Opsi 2** selama minimal 7–14 hari hingga signifikansi statistik tercapai.
4. **Manajemen Rating & Ulasan:**
   - Balas seluruh ulasan bintang 1–3 dalam < 24 jam dan ubah masukan berulang menjadi prioritas update berikutnya.
