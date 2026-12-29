import 'dart:convert';
import 'dart:io';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';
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
  final RemoteConfigService _remoteConfig;

  ReceiptAnalyzerService({RemoteConfigService? remoteConfig})
    : _remoteConfig = remoteConfig ?? sl<RemoteConfigService>();

  Future<ReceiptAnalysisResult> analyzeReceiptImage({
    required String imagePath,
    List<String> availableIncomeCategories = const [],
    List<String> availableExpenseCategories = const [],
    List<String> availablePaymentMethods = const [],
  }) async {
    final file = File(imagePath);
    if (!await file.exists()) {
      throw Exception('File gambar struk tidak ditemukan');
    }

    final Uint8List bytes = await file.readAsBytes();
    final mimeType = detectMimeType(imagePath);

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
      debugPrint('ReceiptAnalyzerService error: $e');
      final err = e.toString().toLowerCase();
      if (err.contains('quota') || err.contains('429')) {
        throw Exception(
          'Batas permintaan AI sementara tercapai, coba beberapa detik lagi',
        );
      }
      if (err.contains('network') ||
          err.contains('offline') ||
          err.contains('host')) {
        throw Exception('Koneksi internet diperlukan untuk membaca struk');
      }
      rethrow;
    }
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
