import 'package:flutter_test/flutter_test.dart';
import 'package:cuan_track/core/services/encryption_service.dart';

void main() {
  group('EncryptionService', () {
    final enc = EncryptionService.instance;

    test('should encrypt string and successfully decrypt it', () {
      const original = 'Makan Siang Nasi Padang';
      final encrypted = enc.encryptString(original);

      expect(encrypted, isNotNull);
      expect(encrypted!.startsWith(EncryptionService.prefix), isTrue);
      expect(encrypted, isNot(equals(original)));

      final decrypted = enc.decryptString(encrypted);
      expect(decrypted, equals(original));
    });

    test('should return plaintext as-is for legacy unencrypted string', () {
      const legacy = 'Data lama tanpa enkripsi';
      final decrypted = enc.decryptString(legacy);
      expect(decrypted, equals(legacy));
    });

    test('should encrypt and decrypt numbers accurately', () {
      const originalAmount = 150000.50;
      final encrypted = enc.encryptNum(originalAmount);

      expect(encrypted, isNotNull);
      expect(encrypted!.startsWith(EncryptionService.prefix), isTrue);

      final decrypted = enc.decryptDouble(encrypted);
      expect(decrypted, equals(originalAmount));
    });

    test('should decrypt legacy raw numbers (double/int)', () {
      expect(enc.decryptDouble(50000), equals(50000.0));
      expect(enc.decryptDouble('75000.25'), equals(75000.25));
      expect(enc.decryptInt(10), equals(10));
    });
  });
}
