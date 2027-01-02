# 05 — Draft Pembaruan Kebijakan Privasi (Privacy Policy) — Cuan Track

> [!IMPORTANT]
> **STATUS: DRAFT — BELUM DITERBITKAN.**
> Sesuai audit codebase, aplikasi belum memiliki URL Privacy Policy tertaut di dalam kode. Harap tinjau draft di bawah, lengkapi bagian bertanda `[ISI ...]`, lalu terbitkan di URL publik HTTPS (misalnya website resmi atau GitHub Pages) sebelum dimasukkan ke Google Play Console.

---

# Kebijakan Privasi Cuan Track

**Terakhir diperbarui:** `[ISI TANGGAL TERBIT]`  
**Pengembang:** `[ISI NAMA PENGEMBANG / ENTITAS]`  
**Aplikasi:** Cuan Track (`com.fanes.cuan_track`)  
**Kontak Dukungan & Privasi:** `[ISI EMAIL DUKUNGAN RESMI]`

Kebijakan Privasi ini menjelaskan bagaimana **Cuan Track** mengumpulkan, menggunakan, melindungi, dan mengelola data Anda saat menggunakan aplikasi pencatat keuangan Cuan Track.

---

## 1. Data yang Kami Kumpulkan

### a. Informasi Akun & Profil
Saat Anda mendaftar atau masuk menggunakan Email/Kata Sandi atau Google Sign-In melalui **Firebase Authentication**, kami menyimpan:
- Nama tampilan (display name)
- Alamat email
- Pengidentifikasi unik akun (User ID / UID)

### b. Catatan Keuangan Pribadi
Data yang Anda masukkan sendiri ke dalam aplikasi, seperti:
- Transaksi pemasukan dan pengeluaran (nominal, judul, kategori, metode pembayaran, tanggal, catatan)
- Anggaran bulanan (budget)
- Target & riwayat tabungan
- Catatan hutang dan piutang

Data keuangan disimpan pada **Google Cloud Firestore** dan dilindungi enkripsi saat transit (HTTPS/TLS) serta enkripsi tingkat field aplikasi (`enc:v1`).

### c. Foto dan Dokumen PDF Struk (Opsional — Scan Struk AI)
Hanya ketika Anda secara aktif menggunakan fitur **Scan Struk AI** (melalui kamera aplikasi, galeri, atau fitur *Share* dari aplikasi lain), gambar atau file PDF bukti transaksi dikirim secara aman ke layanan **Firebase AI Logic (Google Gemini)** untuk mengekstrak informasi transaksi (nominal, nama merchant, kategori, metode pembayaran, tanggal).
- Foto/PDF struk diproses hanya untuk analisis permintaan tersebut dan file sementara pada perangkat dibersihkan secara berkala.
- Hasil ekstraksi **tidak pernah disimpan otomatis** ke catatan keuangan Anda sebelum Anda memeriksa dan menekan tombol konfirmasi simpan.

### d. Percakapan Asisten Keuangan (Opsional)
Hanya ketika Anda mengirim pesan di fitur **Asisten Keuangan**, pertanyaan Anda bersama ringkasan konteks keuangan bulan berjalan (termasuk nama profil, ringkasan transaksi, anggaran, tabungan, dan hutang) dikirim melalui server proxy terautentikasi (**Vercel**) ke layanan **Groq API** untuk menghasilkan jawaban.
- Permintaan diverifikasi menggunakan Firebase ID Token milik akun Anda dan dilindungi batas frekuensi permintaan (*rate limit*).
- Riwayat percakapan Asisten Keuangan hanya tersimpan sementara selama sesi aktif di perangkat dan tidak disimpan secara permanen di database server kami.

### e. Lokasi (Opsional)
Jika Anda memberikan izin lokasi (`ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION`), aplikasi menggunakan layanan **Google Maps** untuk menampilkan lokasi pada fitur peta riwayat transaksi. Anda tetap dapat menggunakan fitur inti pencatatan keuangan tanpa memberikan izin lokasi.

### f. Data Teknis, Keamanan & Iklan
- **Firebase App Check & Google Play Integrity (Android) / Apple DeviceCheck (iOS):** digunakan untuk memverifikasi bahwa permintaan berasal dari instalasi aplikasi asli dan mencegah penyalahgunaan layanan AI.
- **Firebase Cloud Messaging (FCM):** digunakan untuk mengirimkan notifikasi pengingat terkait aplikasi.
- **Google AdMob:** untuk pengguna reguler (non-premium), SDK Google AdMob dapat mengumpulkan *Advertising ID* dan data interaksi iklan untuk menayangkan iklan sesuai kebijakan privasi Google.

### g. Keamanan Lokal (PIN & Biometrik)
PIN aplikasi Anda disimpan secara lokal di penyimpanan aman perangkat (*Android Keystore / iOS Keychain*) dalam bentuk hash kriptografis (PBKDF2) dan **tidak pernah dikirim** ke server kami. Data biometrik (sidik jari/wajah) diproses sepenuhnya oleh sistem operasi perangkat Anda.

---

## 2. Layanan Pihak Ketiga yang Digunakan
Cuan Track menggunakan layanan pihak ketiga tepercaya berikut:
1. **Google Firebase** (Authentication, Cloud Firestore, Remote Config, Cloud Messaging, App Check, Firebase AI Logic / Gemini) — https://firebase.google.com/support/privacy
2. **Groq API** (pemrosesan teks percakapan Asisten Keuangan melalui proxy terautentikasi) — https://groq.com/privacy-policy/
3. **Google AdMob & Google Maps** — https://policies.google.com/privacy

Kami **tidak menjual** data pribadi maupun data keuangan Anda kepada pihak ketiga mana pun.

---

## 3. Penggunaan Kecerdasan Buatan (AI)
Fitur **Scan Struk AI** dan **Asisten Keuangan** memanfaatkan model AI generatif. Meskipun kami berupaya menjaga akurasi berdasarkan data catatan Anda, hasil AI tetap bersifat bantuan pencatatan dan referensi pribadi—bukan nasihat keuangan, investasi, hukum, atau pajak profesional. Anda bertanggung jawab penuh untuk memeriksa kembali setiap transaksi sebelum menyimpannya.

---

## 4. Penyimpanan, Retensi & Penghapusan Akun
- Data akun dan catatan keuangan disimpan selama akun Anda masih aktif.
- Anda dapat menghapus akun langsung melalui menu **Profil → Hapus Akun** di dalam aplikasi, atau mengajukan permintaan penghapusan akun melalui halaman `[ISI URL HALAMAN PENGHAPUSAN AKUN]` / email `[ISI EMAIL DUKUNGAN RESMI]`.
- *(Catatan internal sebelum terbit: pastikan mekanisme penghapusan akun mencakup seluruh subcollection termasuk `savings_categories` serta instruksi manual backup sebelum hapus akun.)*

---

## 5. Privasi Anak-Anak
Cuan Track ditujukan untuk pengguna berusia 13 tahun ke atas (atau 18 tahun ke atas sesuai ketentuan hukum setempat) dan tidak secara sengaja mengumpulkan data pribadi dari anak-anak di bawah usia 13 tahun.

---

## 6. Perubahan Kebijakan Privasi & Kontak
Kami dapat memperbarui Kebijakan Privasi ini sewaktu-waktu apabila terdapat pembaruan fitur atau ketentuan hukum. Tanggal pembaruan terbaru akan ditampilkan di bagian atas halaman ini.

Jika Anda memiliki pertanyaan terkait privasi atau permintaan data, hubungi kami di:
- **Email:** `[ISI EMAIL DUKUNGAN RESMI]`
- **Dukungan:** `[ISI URL SUPPORT / WEBSITE]`
