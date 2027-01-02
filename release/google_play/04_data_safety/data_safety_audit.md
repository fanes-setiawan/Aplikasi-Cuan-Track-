# 04 — Audit Data Safety Google Play (Berbasis Bukti Aktual)

Audit ini memeriksa langsung `pubspec.yaml`, `pubspec.lock`, `AndroidManifest.xml`, layanan jaringan (`GroqRemoteDatasource`, `ReceiptAnalyzerService`, `AdService`, `EncryptionService`, `PinSecurityService`, `AuthRepositoryImpl`), dan backend (`vercel_proxy/`).

> [!IMPORTANT]
> **Prinsip Google Play Data Safety:** Data yang dikirim ke layanan pihak ketiga (termasuk Google Gemini / Firebase AI Logic, Groq API melalui Vercel proxy, dan Google AdMob) **harus dideklarasikan secara jujur** sesuai definisi Google Play ("Collected" dan/atau "Shared"), bukan diasumsikan otomatis aman hanya karena memakai Firebase.

---

## 1. Tabel Audit Aliran Data Aktual

| Jenis Data | Dikumpulkan? | Dibagikan? | Tujuan | Sumber Bukti di Codebase |
| --- | :---: | :---: | --- | --- |
| **Personal Info — Nama & Email** | **Ya** | **Tidak** *(hanya dikirim sebagai konteks prompt teks bila user membuka Asisten Keuangan — lihat baris AI Prompts)* | Autentikasi akun, profil pengguna, personalisasi sapaan Asisten Keuangan | `lib/features/auth/data/repositories/auth_repository_impl.dart`, `lib/features/profile/presentation/pages/account_info_screen.dart`, `lib/features/ai_chat/data/repositories/ai_chat_repository.dart:145-190` |
| **Personal Info — User ID (Firebase UID)** | **Ya** | **Ya** *(diverifikasi via Firebase ID Token JWT di Vercel proxy untuk autentikasi & rate limit per UID)* | Manajemen akun, isolasi data transaksi per user, proteksi rate limit proxy AI | `lib/features/ai_chat/data/datasources/groq_remote_datasource.dart:112-135`, `vercel_proxy/lib/groq_proxy.js:235-282` |
| **Financial Info — Transaksi, Budget, Tabungan, Hutang** | **Ya** | **Ya (ephemeral saat user memakai Asisten Keuangan)** *(ringkasan transaksi bulan berjalan dikirim ke Groq via Vercel proxy hanya saat user mengirim chat)* | Fungsi inti aplikasi (penyimpanan terenkripsi `enc:v1` di Firestore) & analisis Asisten Keuangan | `lib/core/services/encryption_service.dart`, `lib/features/home/data/repositories/firestore_transaction_repository_impl.dart`, `lib/features/ai_chat/data/repositories/ai_chat_repository.dart:192-377` |
| **Photos & Files — Gambar/PDF Struk** | **Ya (opsional, ephemeral)** | **Ya (ke Google Gemini via Firebase AI Logic)** | Ekstraksi teks struk (nominal, merchant, kategori, tanggal) pada fitur Scan Struk AI & Share Intent; file sementara dibersihkan secara lokal | `lib/core/services/receipt_analyzer_service.dart:86-150`, `lib/core/services/share_receipt_service.dart`, `lib/features/smart_capture/domain/services/temp_file_cleaner.dart` |
| **Messages / In-App Prompts — Pesan Chat Asisten Keuangan** | **Ya (ephemeral, tidak disimpan permanen di Firestore)** | **Ya (ke Groq API via Vercel proxy `cuan-track-groq-proxy.vercel.app`)** | Menghasilkan balasan percakapan Asisten Keuangan; riwayat hanya disimpan di memori sesi lokal & dihapus saat reset/ganti akun | `lib/features/ai_chat/data/repositories/ai_chat_repository.dart:48-120`, `vercel_proxy/lib/groq_proxy.js:368-400` |
| **Location — Approximate & Precise Location** | **Ya (opsional)** | **Ya (Google Maps SDK saat membuka peta timeline)** | Menampilkan titik lokasi pengguna & peta lokasi transaksi (`ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`) | `android/app/src/main/AndroidManifest.xml:6-7`, `lib/features/history/presentation/pages/financial_timeline_screen.dart:35-92`, `lib/features/history/presentation/pages/transaction_map_detail_screen.dart:45` |
| **Device or Other IDs (Ad ID, FCM Token, App Check / Play Integrity Token)** | **Ya** | **Ya (Google AdMob & Google Play Integrity / Firebase)** | Penayangan iklan banner/interstitial (`google_mobile_ads`), push notification (`firebase_messaging`), & pencegahan penyalahgunaan (`firebase_app_check`) | `lib/core/services/ad_service.dart`, `lib/core/services/notification_service.dart`, `lib/main.dart:44-58` |
| **App Activity / Interactions** | **Ya (melalui AdMob SDK)** | **Ya (Google AdMob)** | Pengukuran & penayangan iklan pada akun non-premium | `lib/core/services/ad_service.dart`, `pubspec.yaml` (`google_mobile_ads: ^7.0.0`) |
| **Firebase Analytics / Crashlytics** | **Tidak** | **Tidak** | Tidak terpasang di `pubspec.yaml` maupun `pubspec.lock` | Verifikasi `pubspec.lock` (0 entri `firebase_analytics` / `firebase_crashlytics`) |
| **Security Credentials Lokal (PIN Hash & Preferensi Biometrik)** | **Tidak dikirim ke server** | **Tidak** | Disimpan lokal di `flutter_secure_storage` (Keystore/Keychain) dengan PBKDF2-HMAC-SHA256 & salt per-UID; tidak diunggah ke server | `lib/core/services/pin_security_service.dart` |

---

## 2. Rekomendasi Pengisian Formulir Data Safety di Google Play Console

1. **Does your app collect or share any of the required user data types?** → **Yes**
2. **Is all of the user data collected by your app encrypted in transit?** → **Yes**
   - Bukti: seluruh endpoint memakai HTTPS/TLS (`Firebase`, `Firestore`, `Firebase AI Logic`, `https://cuan-track-groq-proxy.vercel.app`, `Groq API`, `AdMob`); `GroqRemoteDatasource._isAllowedProxyUri` menolak HTTP non-localhost.
3. **Do you provide a way for users to request that their data is deleted?**
   - **In-app deletion:** tersedia tombol hapus akun di aplikasi (`AuthRepositoryImpl.deleteAccount()`), **NAMUN** per audit Tahap 13 masih memiliki temuan arsitektur yang perlu diperhatikan (`savings_categories` belum ikut terhapus & urutan penghapusan client-side).
   - **Web deletion URL (WAJIB dari Google Play untuk aplikasi dengan akun):** belum ditemukan URL halaman web penghapusan akun di codebase. **Wajib disiapkan halaman web singkat** (mis. di domain/GitHub Pages/website Privacy Policy Anda) yang menjelaskan cara menghapus akun di dalam aplikasi maupun meminta penghapusan akun via email dukungan.
4. **Centang Kategori Data di Formulir Data Safety:**
   - **Personal info:** Name, Email address, User IDs → *Collected* (App functionality, Account management).
   - **Financial info:** Other financial info (user-entered records) → *Collected* (App functionality) & *Shared* (ephemeral only when user initiates AI Assistant chat).
   - **Photos and videos / Files and docs:** Photos & PDFs → *Collected (Ephemeral, Optional)* & *Shared* (App functionality — hanya ketika user memilih Scan Struk AI / Share bukti transfer ke Google Gemini).
   - **Location:** Approximate & Precise location → *Collected (Optional)* (App functionality — fitur peta riwayat).
   - **Device or other IDs:** *Collected & Shared* (Advertising or marketing via AdMob; Fraud prevention, security, and compliance via Play Integrity/App Check; App functionality via FCM).
   - **App activity:** App interactions (AdMob SDK) → *Collected & Shared* (Advertising or marketing).

---

## 3. Catatan Kritis Retensi & Penghapusan Data
- **File struk sementara:** tidak disimpan ke Cloud Storage / Firestore; diproses di memori/cache sementara lalu dibersihkan oleh `TempFileCleaner` & `ShareReceiptService`.
- **Chat Asisten Keuangan:** tidak disimpan di Firestore; hilang saat sesi di-reset, gaya bicara diganti, akun berganti, atau aplikasi ditutup.
- **Data finansial Firestore:** disimpan terenkripsi (`enc:v1`) selama akun aktif.
- **Risiko yang perlu diketahui sebelum mencentang "Independent Security Review" / klaim penghapusan penuh:** jangan mencentang *Independent Security Review*, dan selesaikan perbaikan `deleteAccount()` (Tahap 13) + verifikasi **Firestore Security Rules** agar klaim retensi & isolasi data 100% solid.
