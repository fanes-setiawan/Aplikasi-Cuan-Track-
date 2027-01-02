# 08 — Checklist Lengkap Google Play Console & Production Security

Gunakan checklist ini satu per satu sebelum mengunggah AAB ke **Internal testing** dan sebelum menekan **Rollout to Production**.

---

## A. Pre-Build & Konfigurasi Kode (Sebelum Build AAB Final)

- [ ] **Konfirmasi `versionCode` terakhir di Play Console:**
  - Versi di `pubspec.yaml` saat ini: `1.0.10+10` (tercatat sejak commit awal Git).
  - Cek **Google Play Console → App bundle explorer** untuk melihat `versionCode` tertinggi yang pernah diunggah.
  - Naikkan `versionCode` minimal +1 dari angka tertinggi di Play Console (mis. `+11` jika terakhir `10`), dan tentukan `versionName` baru (rekomendasi: `2.0.0+11` atau `1.1.0+11`).
- [ ] **Perbaiki AdMob Interstitial Test ID (TEMUAN AUDIT):**
  - Di `lib/core/services/ad_service.dart:61-63`, `interstitialAdUnitId` Android masih memakai ID uji Google (`ca-app-pub-3940256099942544/1033173712`). Ganti ke Unit ID Interstitial produksi (atau muat via `.env`) sebelum rilis publik!
- [ ] **Pindahkan Google Maps API Key di `AndroidManifest.xml:75`:**
  - Ganti nilai literal `AIzaSy...` menjadi `${gmapsApiKey}` (karena `build.gradle.kts:50` sudah menyiapkan `manifestPlaceholders["gmapsApiKey"]`), dan kunci pembatasan key di Google Cloud Console ke package `com.fanes.cuan_track` + SHA-1 Play App Signing.
- [ ] **Tambahkan Guard Anti-Abuse & Biaya pada `ReceiptAnalyzerService` (Direkomendasikan):**
  - Cek `FirebaseAuth.instance.currentUser != null` di level service.
  - Tambahkan cooldown antar-scan (mis. 5 detik) + batas ukuran/kompresi gambar sebelum dikirim ke Gemini.
  - Tambahkan Remote Config kill switch `enable_receipt_scanner` (default `true`).
- [ ] **Pastikan verifikasi lokal bersih:**
  - `dart format --output=none --set-exit-if-changed lib/ test/` → 0 perubahan
  - `flutter analyze` → 0 issues
  - `flutter test test/core/ test/features/` → 100% lulus
  - `flutter build appbundle --release` → sukses, signed dengan release keystore, simbol `libapp.so` hanya mengandung `AndroidPlayIntegrityProvider` (tanpa `AndroidDebugProvider`).

---

## B. Keamanan Firebase & Google Cloud (Wajib Sebelum Rollout Publik)

- [ ] **Firestore Security Rules (`mefolio-web`):**
  - Audit langsung di **Firebase Console → Firestore Database → Rules** (file `firestore.rules` saat ini belum ada di repo).
  - Pastikan semua collection (`transactions`, `users/{uid}/**`, `budgets`, `savings_goals`, `savings_history`, `savings_categories`, `debts`) hanya mengizinkan akses untuk `request.auth != null && request.auth.uid == ...`.
- [ ] **SHA-256 & SHA-1 Play App Signing:**
  - Salin **App signing key certificate SHA-256 & SHA-1** dari Play Console (*Setup → App signing*) → tambahkan di **Firebase Console → Project Settings → Android App (`com.fanes.cuan_track`)**.
- [ ] **Firebase App Check Enforcement:**
  - Pastikan **Firebase AI Logic** tetap berstatus **Enforced** (jangan dinonaktifkan).
  - Pastikan **Play Integrity** aktif & tertaut ke Google Play Console (*Release → App integrity*).
- [ ] **Budget & Quota Alert:**
  - Pasang **Google Cloud Billing Budget Alert** untuk memantau biaya Gemini API dan pantau kuota **Groq Console** + **Vercel**.

---

## C. Checklist Pengisian Google Play Console

### 1. Store Listing (`Grow → Store presence → Main store listing`)
- [ ] **App Name (`id-ID`):** `Cuan Track: Catat Keuangan AI` (29 karakter)
- [ ] **Short Description (`id-ID`):** `Catat pengeluaran, scan struk AI, atur anggaran bulanan & tabungan lebih rapi.` (78 karakter)
- [ ] **Full Description (`id-ID`):** tempel dari `01_store_listing/store_listing_aso.md`
- [ ] *(Opsional)* Tambahkan terjemahan `en-US` dari `01_store_listing/store_listing_aso.md`
- [ ] **App Icon (512 × 512 px):** unggah `02_graphic_assets/app_icon_512.png`
- [ ] **Feature Graphic (1024 × 500 px):** unggah `02_graphic_assets/feature_graphic_1024x500.png`
- [ ] **Phone Screenshots (6 buah, portrait 1080 × 1920 px):** unggah berurutan `03_screenshots/01_*.png` s/d `06_*.png`
- [ ] **Store Settings (`Category & Tags`):** Category `Finance`, 5 tags (`Finance`, `Budgeting`, `Expense tracker`, `Personal finance`, `Money management`)
- [ ] **Contact Details:** isi email dukungan aktif & website (jika ada)

### 2. App Content (`Policy and programs → App content`)
- [ ] **Privacy Policy:** tempel URL publik halaman Kebijakan Privasi (berdasarkan draft `05_privacy_policy/privacy_policy_draft_id.md`)
- [ ] **Ads Declaration:** pilih **Yes, my app contains ads**
- [ ] **App Access (Demo Account):** sediakan kredensial **akun demo** (Email + Password + PIN demo jika aktif) di bagian *App access* agar tim reviewer Google Play dapat masuk dan meninjau fitur transaksi, Scan Struk AI, & Asisten Keuangan tanpa terhambat login/PIN!
- [ ] **Content Rating (IARC):** isi kuesioner usia terbaru (termasuk fitur iklan & AI generatif)
- [ ] **Target Audience & Content:** pilih `18+` (atau `13+`, bukan anak-anak di bawah 13 tahun)
- [ ] **Data Safety:** isi sesuai tabel bukti di `04_data_safety/data_safety_audit.md`
- [ ] **Account Deletion URL:** isi URL publik instruksi penghapusan akun
- [ ] **Financial Features / AI Content Declaration:** pastikan tidak mengklaim layanan pinjaman/bank/nasihat finansial berlisensi (Cuan Track adalah pencatat keuangan pribadi)

### 3. Release & Rollout (`Release → Testing / Production`)
- [ ] **Internal Testing:** unggah `app-release.aab` → tempel release notes dari `06_release_notes/release_notes.md` → jalankan seluruh 10 item di `07_internal_testing/testing_rollout_aso_plan.md` di perangkat asli melalui Play Store.
- [ ] **Production Rollout:** setelah Internal Testing 100% lulus (termasuk Play Integrity pada Scan Struk AI), mulai rollout bertahap **20% → 50% → 100%**.
