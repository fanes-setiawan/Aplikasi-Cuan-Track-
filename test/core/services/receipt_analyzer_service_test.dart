import 'package:flutter_test/flutter_test.dart';
import 'package:cuan_track/core/services/receipt_analyzer_service.dart';

void main() {
  group('ReceiptAnalysisResult.fromJson', () {
    test('parses SeaBank transfer expense receipt accurately', () {
      final res = ReceiptAnalysisResult.fromJson({
        'is_receipt': true,
        'type': 'expense',
        'amount': 125000,
        'title': 'Transfer SeaBank ke Budi',
        'category_suggestion': 'Transfer',
        'payment_method_suggestion': 'SeaBank',
        'date': '2026-12-03T14:30:00',
        'notes': 'Transfer berhasil ke Budi Santoso',
        'confidence': 'high',
      });

      expect(res.isReceipt, isTrue);
      expect(res.isIncome, isFalse);
      expect(res.type, 'expense');
      expect(res.amount, 125000.0);
      expect(res.title, 'Transfer SeaBank ke Budi');
      expect(res.paymentMethodSuggestion, 'SeaBank');
      expect(res.date.year, 2026);
      expect(res.date.month, 12);
      expect(res.date.day, 3);
    });

    test('parses incoming transfer as income with string amount', () {
      final res = ReceiptAnalysisResult.fromJson({
        'is_receipt': true,
        'type': 'INCOME',
        'amount': 'Rp 2500000',
        'title': 'Dana Masuk SeaBank',
        'category_suggestion': 'Gaji',
        'payment_method_suggestion': 'SeaBank',
        'date': null,
        'notes': 'Transfer masuk dari PT Maju',
        'confidence': 'high',
      });

      expect(res.isReceipt, isTrue);
      expect(res.isIncome, isTrue);
      expect(res.amount, 2500000.0);
    });

    test('handles non-receipt image gracefully', () {
      final res = ReceiptAnalysisResult.fromJson({
        'is_receipt': false,
        'type': 'expense',
        'amount': 0,
        'title': '',
        'category_suggestion': '',
        'payment_method_suggestion': '',
        'date': null,
        'notes': '',
        'confidence': 'low',
      });

      expect(res.isReceipt, isFalse);
      expect(res.amount, 0.0);
    });
  });
}
