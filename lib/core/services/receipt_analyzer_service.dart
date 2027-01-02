import 'dart:convert';
import 'dart:io';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'remote_config_service.dart';
import '../../injection_container.dart';

class ReceiptAnalysisResult {
  final bool isReceipt;
  final String type; // 'income' or 'expense'
  final double amount;
  final String title;
  final String categorySuggestion;
  final String paymentMethodSuggestion;
  final DateTime date;
  final String notes;
  final String confidence;

  const ReceiptAnalysisResult({
    required this.isReceipt,
    required this.type,
    required this.amount,
    required this.title,
    required this.categorySuggestion,
    required this.paymentMethodSuggestion,
    required this.date,
    required this.notes,
    required this.confidence,
  });

  bool get isIncome => type == 'income';

  factory ReceiptAnalysisResult.fromJson(Map<String, dynamic> json) {
    final rawType = (json['type'] ?? 'expense').toString().toLowerCase().trim();
    final type = rawType == 'income' ? 'income' : 'expense';

    double amount = 0.0;
    final rawAmount = json['amount'];
    if (rawAmount is num) {
      amount = rawAmount.toDouble();
    } else if (rawAmount is String) {
      final cleaned = rawAmount.replaceAll(RegExp(r'[^0-9.]'), '');
      amount = double.tryParse(cleaned) ?? 0.0;
    }

    DateTime parsedDate = DateTime.now();
    final rawDate = json['date']?.toString();
    if (rawDate != null && rawDate.isNotEmpty && rawDate != 'null') {
      parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
    }

    return ReceiptAnalysisResult(
      isReceipt: json['is_receipt'] == true,
      type: type,
      amount: amount,
      title: (json['title'] ?? '').toString().trim(),
      categorySuggestion: (json['category_suggestion'] ?? '').toString().trim(),
      paymentMethodSuggestion: (json['payment_method_suggestion'] ?? '')
          .toString()
          .trim(),
      date: parsedDate,
      notes: (json['notes'] ?? '').toString().trim(),
      confidence: (json['confidence'] ?? 'medium').toString().toLowerCase(),
    );
  }
}

/// Uses Firebase AI (Gemini multimodal) to analyze shared/uploaded bank,
/// e-wallet, QRIS, or retail receipt images into structured transaction data.
class ReceiptAnalyzerService {
  static const Duration defaultCooldown = Duration(seconds: 4);
  static const int maxPdfBytes = 6 * 1024 * 1024; // 6 MB
  static const int maxRawImageBytes = 12 * 1024 * 1024; // 12 MB
  static const int compressThresholdBytes = 1200 * 1024; // 1.2 MB
  static const int maxImageDimension = 1600;

  static DateTime? _lastRequestAt;

  final RemoteConfigService _remoteConfig;
  final bool Function()? _isAuthenticatedOverride;
  final DateTime Function() _nowProvider;
  final Duration _cooldown;

  ReceiptAnalyzerService({
    RemoteConfigService? remoteConfig,
    bool Function()? isAuthenticatedOverride,
    DateTime Function()? nowProvider,
    Duration cooldown = defaultCooldown,
  }) : _remoteConfig = remoteConfig ?? sl<RemoteConfigService>(),
       _isAuthenticatedOverride = isAuthenticatedOverride,
       _nowProvider = nowProvider ?? DateTime.now,
       _cooldown = cooldown;

  @visibleForTesting
  static void resetCooldownForTest() {
    _lastRequestAt = null;
  }

  bool _isUserAuthenticated() {
    if (_isAuthenticatedOverride != null) {
      return _isAuthenticatedOverride();
    }
    return FirebaseAuth.instance.currentUser != null;
  }

  /// Prepares receipt bytes for Gemini with size/compression safeguards to
  /// prevent oversized uploads and keep AI token/bandwidth costs controlled.
  @visibleForTesting
  static Future<({Uint8List bytes, String mimeType})> preparePayload(
    File file,
    String imagePath,
  ) async {
    final mimeType = detectMimeType(imagePath);
    final fileSize = await file.length();

    if (mimeType == 'application/pdf') {
      if (fileSize > maxPdfBytes) {
        throw Exception(
          'Ukuran file PDF terlalu besar (maksimal 6 MB). Kompres file lalu coba lagi.',
        );
      }
      return (bytes: await file.readAsBytes(), mimeType: mimeType);
    }

    if (fileSize > maxRawImageBytes) {
      throw Exception(
        'Ukuran gambar struk terlalu besar (maksimal 12 MB). Gunakan gambar yang lebih kecil.',
      );
    }

    final rawBytes = await file.readAsBytes();
    if (rawBytes.length <= compressThresholdBytes) {
      return (bytes: rawBytes, mimeType: mimeType);
    }

    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      return (bytes: rawBytes, mimeType: mimeType);
    }

    img.Image processed = decoded;
    if (decoded.width > maxImageDimension ||
        decoded.height > maxImageDimension) {
      processed = decoded.width >= decoded.height
          ? img.copyResize(decoded, width: maxImageDimension)
          : img.copyResize(decoded, height: maxImageDimension);
    }
    final compressed = Uint8List.fromList(
      img.encodeJpg(processed, quality: 82),
    );
    return (bytes: compressed, mimeType: 'image/jpeg');
  }

  Future<ReceiptAnalysisResult> analyzeReceiptImage({
    required String imagePath,
    List<String> availableIncomeCategories = const [],
    List<String> availableExpenseCategories = const [],
    List<String> availablePaymentMethods = const [],
  }) async {
    if (!_remoteConfig.enableReceiptScanner) {
      throw Exception(
        'Fitur Scan Struk AI sedang dinonaktifkan sementara. Silakan catat transaksi secara manual.',
      );
    }

    if (!_isUserAuthenticated()) {
      throw Exception(
        'Silakan masuk ke akun terlebih dahulu untuk memindai struk.',
      );
    }

    final now = _nowProvider();
    if (_lastRequestAt != null && now.difference(_lastRequestAt!) < _cooldown) {
      throw Exception(
        'Tunggu beberapa detik sebelum memindai struk berikutnya.',
      );
    }

    final file = File(imagePath);
    if (!await file.exists()) {
      throw Exception('File gambar struk tidak ditemukan');
    }

    final prepared = await preparePayload(file, imagePath);
    final Uint8List bytes = prepared.bytes;
    final mimeType = prepared.mimeType;

    _lastRequestAt = now;

    final ai = FirebaseAI.googleAI();
    final model = ai.generativeModel(
      model: _remoteConfig.chatAiModel,
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
        temperature: 0.1,
      ),
    );

    final incomeCats = availableIncomeCategories.isNotEmpty
        ? availableIncomeCategories.join(', ')
        : 'Gaji, Bonus, Transfer Masuk, Investasi, Lainnya';
    final expenseCats = availableExpenseCategories.isNotEmpty
        ? availableExpenseCategories.join(', ')
        : 'Makanan & Minuman, Belanja, Transportasi, Tagihan, Transfer, Lainnya';
    final methods = availablePaymentMethods.isNotEmpty
        ? availablePaymentMethods.join(', ')
        : 'SeaBank, BCA, BRI, Mandiri, BNI, GoPay, DANA, OVO, ShopeePay, QRIS, Tunai';

    final prompt =
        '''
Kamu adalah sistem ekstraksi struk keuangan Indonesia (SeaBank, BCA, BRI, Mandiri, BNI, BSI, Jago, GoPay, OVO, DANA, ShopeePay, QRIS, minimarket, restoran, SPBU, marketplace).

Analisa gambar ini secara akurat dan kembalikan HANYA JSON valid (tanpa markdown) dengan struktur tepat berikut:
{
  "is_receipt": boolean,
  "type": "income" atau "expense",
  "amount": number,
  "title": string,
  "category_suggestion": string,
  "payment_method_suggestion": string,
  "date": "YYYY-MM-DDTHH:mm:ss" atau null,
  "notes": string,
  "confidence": "high" | "medium" | "low"
}

ATURAN ANALISIS:
1. "is_receipt": true jika gambar adalah bukti transfer, struk pembayaran, mutasi transaksi, invoice, atau nota belanja. false jika gambar bukan bukti transaksi.
2. "type":
   - "income" jika transaksi berupa UANG MASUK: "Transfer Masuk", "Dana Masuk", "Terima Dana", "Top Up Masuk", "Bunga Tabungan", "Cashback", "Refund", "Gaji", tanda "+Rp", atau pengirim mengirim uang ke pemilik rekening.
   - "expense" jika transaksi berupa UANG KELUAR: "Transfer Berhasil" / "Transfer Keluar" / "Pembayaran Berhasil" / "Bayar QRIS" / "Transaksi Berhasil" ke merchant/orang lain, struk kasir/belanja, tagihan, tanda "-Rp".
3. "amount": total nominal akhir dalam Rupiah berupa angka murni (misal 50000, bukan "Rp 50.000"). Jika ada biaya admin dan tertera "Total Pembayaran" / "Total", gunakan Total akhir.
4. "title": judul singkat maksimal 4 kata dalam Bahasa Indonesia (misal "Transfer SeaBank ke Budi", "QRIS Kopi Kenangan", "Belanja Indomaret", "Terima Dana SeaBank").
5. "category_suggestion": pilih yang PALING COCOK dari daftar kategori user:
   - Jika income: [$incomeCats]
   - Jika expense: [$expenseCats]
6. "payment_method_suggestion": nama bank/e-wallet/sumber dana yang terdeteksi di struk (utamakan cocokkan dengan: [$methods]).
7. "date": tanggal & jam transaksi dari struk dalam format ISO-8601 (misal "2026-12-03T14:30:00"). Jika tahun tidak tertulis, gunakan tahun ${DateTime.now().year}. Jika tidak ada tanggal, isi null.
8. "notes": ringkasan singkat (nama merchant/penerima/pengirim + nomor referensi singkat jika ada, maksimal 120 karakter).
''';

    try {
      final response = await model.generateContent([
        Content.multi([TextPart(prompt), InlineDataPart(mimeType, bytes)]),
      ]);

      final rawText = response.text?.trim() ?? '';
      if (rawText.isEmpty) {
        throw Exception('AI tidak mengembalikan hasil analisis');
      }

      final parsedMap = _parseJsonObject(rawText);
      return ReceiptAnalysisResult.fromJson(parsedMap);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('ReceiptAnalyzerService failed: ${e.runtimeType}');
      }
      throw Exception(mapErrorMessage(e));
    }
  }

  /// Maps raw SDK/network exceptions into clear, non-sensitive Indonesian
  /// messages that distinguish App Check, connectivity, quota, and AI errors.
  static String mapErrorMessage(Object error) {
    final raw = error.toString().replaceFirst('Exception: ', '').trim();
    final err = raw.toLowerCase();

    if (err.contains('app check') ||
        err.contains('app-check') ||
        err.contains('appcheck') ||
        err.contains('attestation') ||
        err.contains('play integrity')) {
      return 'Verifikasi keamanan aplikasi (App Check) gagal. Pastikan aplikasi terpasang resmi lalu coba lagi.';
    }

    if (err.contains('quota') ||
        err.contains('429') ||
        err.contains('resource_exhausted') ||
        err.contains('too many requests')) {
      return 'Batas permintaan AI sementara tercapai, coba beberapa detik lagi.';
    }

    if (err.contains('network') ||
        err.contains('offline') ||
        err.contains('socketexception') ||
        err.contains('failed host lookup') ||
        err.contains('handshake') ||
        err.contains('timeout') ||
        err.contains('timed out') ||
        err.contains('koneksi internet')) {
      return 'Koneksi internet bermasalah. Pastikan jaringan lancar lalu coba lagi.';
    }

    const safeKnownMessages = <String>[
      'File gambar struk tidak ditemukan',
      'AI tidak mengembalikan hasil analisis',
      'Format respons AI tidak valid',
      'Fitur Scan Struk AI sedang dinonaktifkan sementara. Silakan catat transaksi secara manual.',
      'Silakan masuk ke akun terlebih dahulu untuk memindai struk.',
      'Tunggu beberapa detik sebelum memindai struk berikutnya.',
      'Ukuran file PDF terlalu besar (maksimal 6 MB). Kompres file lalu coba lagi.',
      'Ukuran gambar struk terlalu besar (maksimal 12 MB). Gunakan gambar yang lebih kecil.',
    ];
    for (final known in safeKnownMessages) {
      if (raw == known) return known;
    }

    return 'Gagal menganalisis gambar struk saat ini. Pastikan gambar jelas lalu coba lagi atau catat manual.';
  }

  Map<String, dynamic> _parseJsonObject(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned
          .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }

    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start != -1 && end != -1 && end > start) {
      cleaned = cleaned.substring(start, end + 1);
    }

    final decoded = jsonDecode(cleaned);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw Exception('Format respons AI tidak valid');
  }

  static String detectMimeType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }
}
