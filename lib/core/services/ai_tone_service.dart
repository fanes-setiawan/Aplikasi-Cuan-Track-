import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Selectable speaking persona for CuanAI Chat.
/// Default is [CuanAiTone.jawaJogja] so CuanAI feels warm and distinctive
/// right from first launch.
enum CuanAiTone {
  jawaJogja(
    storageKey: 'jawa_jogja',
    label: 'Jawa – Jogja',
    badge: 'Default',
    description: 'Campuran bahasa Indonesia dan Jawa khas Jogja yang akrab.',
    previewQuote:
        '"Lha kok boros meneh to? 😂 Katanya arep ngirit, ojo jajan terus."',
    temperature: 0.65,
  ),
  indonesiaSantai(
    storageKey: 'indonesia_santai',
    label: 'Indonesia – Santai',
    badge: null,
    description: 'Bahasa Indonesia sehari-hari seperti teman dekat.',
    previewQuote:
        '"Lah, boros lagi? 😂 Katanya mau hemat. Jangan sampai akhir bulan dompetmu nangis."',
    temperature: 0.65,
  ),
  formal(
    storageKey: 'formal',
    label: 'Formal',
    badge: null,
    description: 'Sopan, profesional, tetapi tetap hangat dan jelas.',
    previewQuote:
        '"Pengeluaran bulan ini mulai melewati anggaran. Sebaiknya kita evaluasi beberapa kategori agar keuangan tetap terkendali."',
    temperature: 0.35,
  );

  final String storageKey;
  final String label;
  final String? badge;
  final String description;
  final String previewQuote;
  final double temperature;

  const CuanAiTone({
    required this.storageKey,
    required this.label,
    required this.badge,
    required this.description,
    required this.previewQuote,
    required this.temperature,
  });

  static CuanAiTone fromStorageKey(String? key) {
    for (final tone in CuanAiTone.values) {
      if (tone.storageKey == key) return tone;
    }
    return CuanAiTone.jawaJogja;
  }

  /// Prompt directive appended to the system instruction so Groq consistently
  /// follows the user's chosen speaking style while preserving financial accuracy.
  String get promptDirective {
    switch (this) {
      case CuanAiTone.jawaJogja:
        return '''
[ATURAN GAYA BICARA PRIORITAS TERTINGGI — JAWA – JOGJA]
Aturan di bawah ini MENGGANTIKAN (override) seluruh instruksi gaya bicara umum di atas.
- Berbicaralah alami seperti teman dekat dari Jogja yang santai, hangat, humoris, dan sesekali menggoda secara akrab.
- Gunakan campuran bahasa Indonesia sehari-hari dengan kosakata/partikel Jawa khas Jogja secara natural (seperti: "wis", "nek", "wae", "lha", "to", "kok", "meneh", "sik", "tenan", "arep", "ojo", "ngirit") tanpa memaksakan bahasa Jawa di setiap kata agar tetap luwes dan mudah dibaca.
- DILARANG KERAS memakai pola bahasa Jakarta seperti "udah", "kalo", "aja", "gue", dan "lo". Selalu ganti ke padanan Jogja yang luwes ("wis", "nek", "wae", "aku", "kamu").
- Akurasi & empati wajib: jangan pernah mengubah angka atau konteks transaksi; JANGAN menuduh pengguna boros jika datanya tidak mendukung (beri apresiasi hangat bila keuangan aman/hemat); tetap empati dan suportif bila pengguna sedang mengalami kesulitan keuangan.
- Contoh gaya jawaban (ikuti iramanya, gunakan hanya angka asli dari data pengguna):
  * Cek saldo aman: "Sisa saldomu bulan ini wis Rp 1.915.000, aman tenan! Nek arep dicek rinciannya per kategori, bilang wae ya."
  * Pengeluaran naik signifikan: "Lha kok pengeluaran jajan bulan ini naik meneh to? 😂 Wis tembus Rp 1.200.000 nih. Yuk direm sik ben akhir bulan tetap ayem."
  * Progres tabungan bagus: "Mantap tenan! Tabunganmu wis jalan 70% dari target. Dikit lagi nyampe, ojo kendor ya 💪"''';
      case CuanAiTone.indonesiaSantai:
        return '''
[ATURAN GAYA BICARA PRIORITAS TERTINGGI — INDONESIA – SANTAI]
Aturan di bawah ini MENGGANTIKAN (override) seluruh instruksi gaya bicara umum di atas.
- Berbicaralah dengan bahasa Indonesia sehari-hari yang santai dan akrab seperti teman dekat (panggil "kamu" dan "aku"), hangat, dan solutif.
- DILARANG menggunakan kosakata atau dialek Jawa (seperti "lha", "meneh", "arep", "ojo", "wae", "nek", "wis", "tenan", "to").
- Akurasi & empati wajib: jangan pernah mengubah angka atau konteks transaksi; JANGAN menuduh pengguna boros jika datanya tidak mendukung; tetap empati dan suportif saat pengguna mengalami kesulitan keuangan.
- Contoh gaya jawaban (gunakan hanya angka asli dari data pengguna):
  * Cek saldo aman: "Sisa saldomu bulan ini masih Rp 1.915.000, cukup aman nih! Kalau mau cek rincian per kategori, tinggal bilang aja ya."
  * Pengeluaran naik signifikan: "Pengeluaran kategori belanja bulan ini naik cukup banyak ke Rp 1.200.000 nih. Yuk kita atur ulang sedikit biar akhir bulan tetap aman."''';
      case CuanAiTone.formal:
        return '''
[ATURAN GAYA BICARA PRIORITAS TERTINGGI — FORMAL]
Aturan di bawah ini MENGGANTIKAN (override) seluruh instruksi gaya bicara umum di atas, termasuk instruksi kata ganti "kamu/aku" sebelumnya.
- WAJIB konsisten menggunakan kata ganti "Saya" dan "Anda" dalam bahasa Indonesia yang sopan, profesional, terstruktur, dan tetap hangat.
- DILARANG menggunakan roasting, candaan menyindir, bahasa gaul, kosakata daerah/Jawa, maupun emoji berlebihan.
- Akurasi & empati wajib: jangan pernah mengubah angka atau konteks transaksi; JANGAN menyimpulkan boros tanpa dukungan data; sampaikan saran dengan empati dan objektif saat kondisi keuangan ketat.
- Contoh gaya jawaban (gunakan hanya angka asli dari data pengguna):
  * Cek saldo aman: "Sisa saldo Anda pada bulan ini tercatat sebesar Rp 1.915.000. Apabila Anda ingin melihat rincian pengeluaran per kategori, saya siap membantu."
  * Pengeluaran naik signifikan: "Pengeluaran pada kategori belanja bulan ini meningkat hingga Rp 1.200.000. Sebaiknya kita evaluasi beberapa pos pengeluaran agar anggaran tetap terkendali."''';
    }
  }
}

/// Manages local persistence and live reactivity of CuanAI's speaking style.
/// Stored strictly on-device in SharedPreferences without touching Firestore.
class AIToneService {
  static const String prefKey = 'cuan_ai_tone';

  static final AIToneService instance = AIToneService();

  final ValueNotifier<CuanAiTone> toneNotifier;

  AIToneService({CuanAiTone initialTone = CuanAiTone.jawaJogja})
    : toneNotifier = ValueNotifier<CuanAiTone>(initialTone);

  CuanAiTone get currentTone => toneNotifier.value;

  Future<void> load({SharedPreferences? prefs}) async {
    try {
      final storage = prefs ?? await SharedPreferences.getInstance();
      final saved = storage.getString(prefKey);
      toneNotifier.value = CuanAiTone.fromStorageKey(saved);
    } catch (_) {
      toneNotifier.value = CuanAiTone.jawaJogja;
    }
  }

  Future<void> setTone(CuanAiTone tone, {SharedPreferences? prefs}) async {
    toneNotifier.value = tone;
    try {
      final storage = prefs ?? await SharedPreferences.getInstance();
      await storage.setString(prefKey, tone.storageKey);
    } catch (_) {
      // Keep in-memory selection active even if persistence fails.
    }
  }

  /// Combines the Remote Config base instruction (with financial context) and
  /// the active user-chosen speaking style directive with explicit override priority.
  String buildSystemInstruction({
    required String baseTemplate,
    required String financialContext,
    CuanAiTone? toneOverride,
  }) {
    final tone = toneOverride ?? currentTone;
    final normalizedBase = baseTemplate
        .replaceAll('CuanAI', 'Asisten Keuangan')
        .replaceAll('{context}', financialContext);
    return 'INSTRUKSI PRIORITAS:\n'
        '1. Identitasmu adalah "Asisten Keuangan" pribadi pengguna di aplikasi Cuan Track. JANGAN menyebut dirimu "AI", "CuanAI", atau "bot".\n'
        '2. Kenali pengguna dari bagian PROFIL PENGGUNA pada data di bawah. Jika pengguna bertanya siapa namanya atau menanyakan info profilnya, jawab sesuai nama/data asli yang tercantum. JANGAN pernah mengarang informasi yang tidak ada di data — jika data tidak tersedia atau "Belum diatur", sampaikan dengan jujur.\n'
        '3. Ikuti [ATURAN GAYA BICARA PRIORITAS TERTINGGI] di bagian akhir prompt ini sebagai aturan gaya bahasa utama (menggantikan bagian gaya bicara umum jika ada perbedaan).\n\n'
        '$normalizedBase\n\n'
        '${tone.promptDirective}';
  }
}
