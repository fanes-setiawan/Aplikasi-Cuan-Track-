# CUAN TRACK — Google Play Store Release Readiness Report

**Tanggal Audit & Persiapan:** 29 Desember 2026  
**Aplikasi:** Cuan Track (`com.fanes.cuan_track`)  
**Firebase Project:** `mefolio-web`  
**Versi Lokal Saat Ini (`pubspec.yaml`):** `1.0.10+10`  
**Status Akhir Kesiapan Rilis:** **`NOT READY`** *(untuk public rollout langsung ke 100% pengguna Play Store; seluruh paket ASO, aset grafis, Data Safety, draft Privacy Policy, dan AAB Release sudah siap untuk Anda review dan dilanjutkan ke perbaikan pra-rilis + Google Play Internal Testing).*

---

## 1. Status Setiap Bagian

| Bagian | Cakupan | Status | Ringkasan |
| :---: | --- | :---: | --- |
| **A** | Audit Kondisi Aplikasi | **Selesai** | Seluruh SDK, fitur, izin Android, URL, & riwayat versi telah diverifikasi langsung dari codebase. |
| **B** | Optimasi ASO Google Play | **Selesai** | 3 alternatif App Name & Short Description, Full Description (`id-ID` & `en-US`), kategori `Finance`, 5 tags, dan Release Notes siap tempel. |
| **C** | Persiapan Aset Play Store | **Selesai** | Icon `512×512`, Feature Graphic `1024×500`, dan 6 portrait screenshot `1080×1920` dari render asli Flutter dengan akun demo *Raka Pratama* (nol data pribadi). |
| **D** | Data Safety & Privacy Policy | **Selesai (Draft)** | Tabel aliran data berbasis bukti kode + rekomendasi formulir Data Safety + draft Privacy Policy siap ditinjau & diterbitkan ke URL publik. |
| **E** | Production Security | **Ada Temuan** | App Check Release AAB 100% bersih (`AndroidPlayIntegrityProvider` & `AppleDeviceCheckProvider`), namun Firestore Rules produksi belum terverifikasi, AdMob Interstitial masih Test ID, Maps key masih literal di Manifest, dan Scan Struk AI belum punya rate limit/guard biaya. |
| **F** | Release Preparation & AAB | **Terverifikasi Lokal** | `dart format` (0 perubahan), `flutter analyze` (0 issues), `104/104` tests lulus, `app-release.aab` (75.0 MB) terbuild & tertandatangani release keystore. Kenaikan `versionCode` menunggu konfirmasi Play Console. |
| **G** | Strategi Peluncuran & ASO | **Selesai** | Rencana Internal Testing 10 poin, staged rollout `20% → 50% → 100%`, monitoring Android Vitals/Gemini/Groq, & Store Listing Experiments. |
| **H** | Struktur Output | **Selesai** | Seluruh dokumen dan aset tersimpan rapi di `release/google_play/`. |

---

## 2. Daftar File yang Berhasil Dibuat (`release/google_play/`)

- `01_store_listing/store_listing_aso.md` — 3 opsi App Name, 3 opsi Short Description, Full Description (`id-ID` & `en-US`), kategori & 5 tags.
- `02_graphic_assets/app_icon_512.png` — Hi-Res App Icon `512 × 512 px` (PNG RGB, Connected C Rose Pink di atas `#FFFFFF`).
- `02_graphic_assets/feature_graphic_1024x500.png` — Feature Graphic `1024 × 500 px` (PNG RGB, Cuan Flow Rose Pink + mockup Dashboard demo).
- `03_screenshots/01_home_dashboard.png` — Slide 1 (`1080 × 1920 px`): *Pantau Saldo & Arus Kas Sekali Lihat*.
- `03_screenshots/02_scan_struk_ai.png` — Slide 2 (`1080 × 1920 px`): *Foto Struk atau Share Bukti Transfer*.
- `03_screenshots/03_asisten_keuangan.png` — Slide 3 (`1080 × 1920 px`): *Tanya Keuanganmu ke Asisten Pribadi*.
- `03_screenshots/04_statistik_analitik.png` — Slide 4 (`1080 × 1920 px`): *Pahami Pengeluaran Lewat Grafik Jelas*.
- `03_screenshots/05_anggaran_tabungan.png` — Slide 5 (`1080 × 1920 px`): *Atur Budget & Capai Target Finansial*.
- `03_screenshots/06_keamanan_tema_gelap.png` — Slide 6 (`1080 × 1920 px`): *Tema Gelap Elegan & Data Terenkripsi* (Dark Emerald).
- `04_data_safety/data_safety_audit.md` — Audit aliran data aktual, tabel bukti per SDK, dan panduan pengisian Data Safety Play Console.
- `05_privacy_policy/privacy_policy_draft_id.md` — Draft lengkap Kebijakan Privasi (mencakup Firebase, Gemini, Groq proxy, AdMob, App Check, Lokasi, & Penghapusan Akun).
- `06_release_notes/release_notes.md` — Release notes siap tempel (`id-ID`, `en-US`, dan Internal Testing).
- `07_internal_testing/testing_rollout_aso_plan.md` — Checklist Internal Testing perangkat nyata, rencana staged rollout, monitoring & eksperimen ASO.
- `08_production_checklist/play_console_checklist.md` — Checklist operasional langkah-demi-langkah Play Console & keamanan produksi.
- `RELEASE_READINESS_REPORT.md` — Laporan ringkasan kesiapan rilis ini.

---

## 3. Temuan yang Perlu Diperbaiki Sebelum Public Rollout

| Prioritas | Temuan | Sumber Bukti | Dampak & Rekomendasi |
| :---: | --- | --- | --- |
| **CRITICAL** | **Firestore Security Rules tidak ada di repo & belum diverifikasi di produksi `mefolio-web`** | `firestore.rules` tidak ditemukan | Risiko isolasi data multi-user. Audit & pastikan semua collection membatasi akses strictly ke `request.auth.uid`. |
| **CRITICAL** | **Play Integrity belum teruji lewat Google Play Internal Testing** | Uji Samsung A16 baru memakai `AndroidDebugProvider` | Scan Struk AI bisa gagal `403` pada user Play Store jika Play App Signing SHA-256 belum terdaftar atau Play Integrity API belum ditautkan. |
| **HIGH** | **AdMob Interstitial Android masih memakai Google Test Ad Unit ID** | `lib/core/services/ad_service.dart:61-63` (`ca-app-pub-3940256099942544/1033173712`) | Menampilkan iklan label *"Test Ad"* ke user production & berisiko melanggar kebijakan AdMob/Play Store. Ganti ke Unit ID Interstitial produksi (atau nonaktifkan sementara). |
| **HIGH** | **Belum ada proteksi biaya & rate limit khusus Scan Struk AI (`ReceiptAnalyzerService`)** | `lib/core/services/receipt_analyzer_service.dart:76-97` | User dapat memicu request Gemini berulang / mengirim gambar & PDF besar tanpa batas. Tambahkan auth guard, cooldown, batas ukuran/kompresi file, & Remote Config kill switch `enable_receipt_scanner`. |
| **MEDIUM** | **Google Maps API key masih ditulis literal di `AndroidManifest.xml:75`** | `android/app/src/main/AndroidManifest.xml:75` | Ganti menjadi `${gmapsApiKey}` (sudah disiapkan di `build.gradle.kts:50`) dan kunci API key restriction di Google Cloud Console ke `com.fanes.cuan_track` + SHA-1 Play App Signing. |
| **MEDIUM** | **Belum ada URL Privacy Policy & Account Deletion publik di dalam aplikasi / web** | Audit URL di `lib/` | Wajib diisi di Play Console (*App content → Privacy Policy* & *Data Safety → Account deletion URL*). |
| **MEDIUM** | **Penghapusan akun (`deleteAccount`) belum mencakup `savings_categories` & urutan client-side masih berisiko** | Audit Tahap 13 (`auth_repository_impl.dart:173`) | Jangan mengklaim penghapusan penuh otomatis tanpa catatan sebelum migrasi arsitektur delete account selesai. |
| **LOW** | **iOS Bundle ID masih placeholder `com.example.cuanTrack`** | `ios/Runner.xcodeproj/project.pbxproj`, `GoogleService-Info.plist` | Tidak memblokir rilis Android Play Store; wajib diubah sebelum rilis iOS App Store. |

---

## 4. Informasi yang Masih Membutuhkan Konfirmasi Anda

1. **`versionCode` tertinggi saat ini di Google Play Console** (*App bundle explorer*): versi lokal saat ini `1.0.10+10`. Mohon konfirmasi apakah `versionCode` terakhir di Play Console adalah `10` (sehingga update berikutnya naik ke `11`, misalnya `2.0.0+11` atau `1.1.0+11`).
2. **AdMob Interstitial Production Ad Unit ID** untuk Android (untuk mengganti Test ID `ca-app-pub-3940256099942544/1033173712` di `ad_service.dart`).
3. **URL Publik Privacy Policy & URL Account Deletion** (setelah Anda meninjau & menerbitkan draft `05_privacy_policy/privacy_policy_draft_id.md`).
4. **Email Dukungan Resmi** untuk dicantumkan di Play Console & Privacy Policy.
5. **Akun Demo (Email + Password + PIN)** yang akan diserahkan di menu *App access* Play Console agar tim reviewer Google Play bisa meninjau aplikasi tanpa terhambat login/PIN.
6. **Play App Signing SHA-256 & SHA-1** dari Play Console (*Setup → App signing*) untuk didaftarkan ke Firebase Console `mefolio-web`.

---

## 5. Rekomendasi Listing ASO Terbaik

- **App Name (`id-ID`):** `Cuan Track: Catat Keuangan AI` *(29 / 30 karakter)*
- **Short Description (`id-ID`):** `Catat pengeluaran, scan struk AI, atur anggaran bulanan & tabungan lebih rapi.` *(78 / 80 karakter)*
- **Category:** `Finance`
- **Tags (5):** `Finance`, `Budgeting`, `Expense tracker`, `Personal finance`, `Money management`
- **Listing Tambahan:** Aktifkan `en-US` (`Cuan Track: AI Expense Budget`) untuk menangkap pencarian dari perangkat berbahasa Inggris di Indonesia.

---

## 6. Risiko Penolakan (Rejection) Google Play & Mitigasinya

| Risiko Penolakan Play Store | Mitigasi Wajib |
| --- | --- |
| **Data Safety Mismatch** (SDK AdMob / Maps / Gemini / Groq tidak cocok dengan deklarasi) | Ikuti persis tabel bukti di `04_data_safety/data_safety_audit.md`; deklarasikan pemrosesan foto/PDF (Gemini), prompt AI (Groq), Lokasi (Maps), & Device/Ad ID (AdMob). |
| **Missing / Broken Account Deletion URL** | Terbitkan halaman web publik yang menjelaskan cara hapus akun di aplikasi & kontak penghapusan data, lalu tempel di Data Safety. |
| **App Access Blocked by Login / PIN** | Isi kredensial **akun demo** yang valid di menu *App content → App access*. |
| **Test Ad di Production Build** | Ganti `interstitialAdUnitId` Test ID di `ad_service.dart` sebelum upload ke Production. |
| **Misleading AI / Financial Advice Claims** | Pertahankan disclaimer di Full Description & Privacy Policy bahwa AI hanya untuk pencatatan & referensi pribadi, bukan nasihat finansial profesional, dan transaksi tidak pernah auto-save. |
| **Play Integrity Failure saat Review** | Verifikasi Play App Signing SHA-256 di Firebase Console + uji instalasi via **Internal testing** terlebih dahulu sebelum mengajukan review Production. |

---

## 7. Status Akhir Kesiapan Rilis

- **Paket Persiapan ASO, Aset Grafis & Dokumentasi (`release/google_play/`):** **100% SIAP REVIEW**
- **Build AAB & Regression Suite Lokal:** **LULUS** (`dart format` 0 perubahan, `flutter analyze` 0 issues, `104/104` test lulus, `app-release.aab` 75.0 MB signed dengan release keystore & 100% `AndroidPlayIntegrityProvider`)
- **Status Kesiapan Public Production Rollout:** **`NOT READY`** — selesaikan dulu 4 item pra-rilis berikut sebelum mengunggah ke Production:
  1. Verifikasi **Firestore Security Rules** produksi di `mefolio-web`.
  2. Ganti **AdMob Interstitial Test ID**, pindahkan **Maps API key** ke `${gmapsApiKey}`, tambahkan **guard biaya/rate-limit Scan Struk AI**, & naikkan **`versionCode`**.
  3. Terbitkan **Privacy Policy** & **Account Deletion URL** publik.
  4. Daftarkan **Play App Signing SHA-256** di Firebase Console lalu loloskan uji **Google Play Internal Testing** (terutama **Scan Struk AI dengan Play Integrity**).
