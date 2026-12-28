# Cuan Track — CUAN FLOW (Connected Finance) Brand Assets

Dokumen ini menjelaskan identitas visual, sumber aset tunggal (*single source of truth*), animasi splash **Connected Motion**, serta langkah regenerasi launcher icon dan native splash untuk Android & iOS.

---

## 1. Identitas & Palet Warna

**Konsep**: **CUAN FLOW — Connected Finance**
Simbol geometris abstrak **Connected C**: dua busur luar Emerald yang menyatu secara organik, satu aliran busur dalam Mint yang dinamis, dan satu simpul pusat (*Control Hub*) yang melambangkan seluruh aktivitas keuangan terhubung dalam satu kendali.

| Token | Hex | Penggunaan |
| :--- | :--- | :--- |
| Emerald | `#059669` | Warna utama simbol, aksen wordmark `TRACK`, simpul pusat |
| Deep Emerald | `#047857` | Kedalaman gradasi busur luar |
| Mint | `#6EE7B7` | Aliran busur dalam & kilau halus (*soft glow*) |
| White | `#FFFFFF` | Background launcher icon & splash screen |
| Dark Ink | `#0F172A` | Wordmark `CUAN` & varian monokrom gelap |

---

## 2. Daftar Aset Master (`assets/brand/`)

Seluruh SVG, PNG resolusi tinggi, dan `CuanFlowLogoPainter` di Flutter berbagi koordinat parametrik `0..100` yang sama persis (`tool/generate_brand_assets.py`).

### Master SVG
- `assets/brand/cuan_flow_symbol_color.svg` — Simbol penuh warna
- `assets/brand/cuan_flow_symbol_white.svg` — Monokrom putih (untuk latar gelap)
- `assets/brand/cuan_flow_symbol_dark.svg` — Monokrom gelap (untuk cetak / dokumen terang)
- `assets/brand/cuan_flow_wordmark_light.svg` — Simbol + wordmark `CUAN TRACK` (latar terang)
- `assets/brand/cuan_flow_wordmark_dark.svg` — Simbol + wordmark `CUAN TRACK` (latar gelap)

### Master PNG Resolusi Tinggi
- `assets/brand/cuan_flow_symbol_color.png` — 1024×1024 transparan (full color)
- `assets/brand/cuan_flow_symbol_white.png` — 1024×1024 transparan (white monochrome)
- `assets/brand/cuan_flow_symbol_dark.png` — 1024×1024 transparan (dark monochrome)
- `assets/brand/cuan_flow_launcher_foreground.png` — 1024×1024 transparan (proporsi 86% sebelum `<inset 16%>` otomatis dari `flutter_launcher_icons`, menghasilkan ~58,5% di dalam safe zone 66dp Android Adaptive Icon)
- `assets/brand/cuan_flow_launcher_monochrome.png` — 1024×1024 transparan (Android 13+ Material You themed icon)
- `assets/brand/cuan_flow_ios_icon.png` — 1024×1024 latar solid `#FFFFFF` tanpa alpha channel (standar Apple App Store)
- `assets/brand/cuan_flow_splash_seed.png` & `cuan_flow_splash_seed_512.png` — Titik pusat Emerald lembut untuk Native Splash agar handoff ke frame `t = 0 ms` animasi **Connected Motion** mulus tanpa kedipan (*zero double splash*)
- `assets/logo/logo_app.png` & `assets/logo/logo_app.svg` — Tersinkronisasi otomatis untuk snackbar & watermark laporan PDF

---

## 3. Animasi Splash Screen (**Connected Motion**)

Implementasi di `lib/core/widgets/cuan_flow_logo.dart` dan `lib/features/splash/presentation/pages/splash_screen.dart` memakai `AnimationController` + `CustomPainter` dalam `RepaintBoundary` (tanpa video/GIF):

| Rentang Waktu | Fase | Visual |
| :--- | :--- | :--- |
| `0 – 400 ms` | Kemunculan simpul | Titik cahaya muncul mengelilingi titik pusat Native Splash |
| `400 – 900 ms` | Pendekatan aliran | Busur geometris mendekat dan mulai menggambar lintasan |
| `900 – 1.400 ms` | Pembentukan simbol | Busur luar & dalam menyatu membentuk simbol **Connected C** |
| `1.400 – 1.800 ms` | Kilau lembut | Scale-up halus (`1.0 → 1.045 → 1.0`) + *radial emerald glow* |
| `1.800 – 2.200 ms` | Wordmark reveal | `CUAN TRACK` + `Connected Finance` fade-in dengan slide halus |

- **Reduced Motion**: Bila pengaturan aksesibilitas perangkat (`MediaQuery.disableAnimations`) aktif, animasi langsung loncat ke tampilan final yang tenang tanpa menunggu 2,2 detik.
- **Paralel dengan Inisialisasi**: Autentikasi (`AuthBloc`), `RemoteConfig`, dan pengecekan versi tetap berjalan paralel dan tidak diblokir oleh animasi.

---

## 4. Cara Regenerasi Aset, Launcher Icon & Native Splash

Jika ingin menyesuaikan geometri, warna, atau padding ikon di masa depan:

```bash
# 1. Regenerasi seluruh SVG dan PNG master dari satu sumber parametrik
python3 tool/generate_brand_assets.py

# 2. Regenerasi Android Adaptive Icon (mipmap-anydpi-v26 + legacy) & iOS AppIcon (21 ukuran)
dart run flutter_launcher_icons

# 3. Regenerasi Native Splash Android (pre-12 & Android 12+ values-v31) & iOS LaunchScreen
dart run flutter_native_splash:create
```

File konfigurasi terkait:
- `tool/generate_brand_assets.py`
- `flutter_launcher_icons.yaml`
- `flutter_native_splash.yaml`
