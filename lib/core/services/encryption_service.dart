import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class EncryptionService {
  EncryptionService._();
  static final EncryptionService instance = EncryptionService._();

  // Prefix to easily identify whether a string is already encrypted or legacy plaintext
  static const String prefix = 'enc:v1:';

  // Fallback 32-byte key seed if .env is missing or empty
  static const String _defaultSeed = 'CuanTrack_Secret_Key_32_Bytes_Long_Prod!';

  enc.Encrypter? _encrypter;

  enc.Encrypter get _cipher {
    if (_encrypter != null) return _encrypter!;

    String? rawKey;
    try {
      if (dotenv.isInitialized) {
        rawKey = dotenv.env['DATA_ENCRYPTION_KEY']?.trim();
      }
    } catch (_) {
      rawKey = null;
    }
    final seed = (rawKey != null && rawKey.isNotEmpty) ? rawKey : _defaultSeed;

    // Use SHA-256 to guarantee an exact 32-byte (256-bit) AES key regardless of seed length
    final keyBytes = sha256.convert(utf8.encode(seed)).bytes;
    final key = enc.Key(Uint8List.fromList(keyBytes));

    _encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    return _encrypter!;
  }

  /// Encrypts a plaintext string. Returns format: enc:v1:base64Iv:base64Ciphertext
  /// If [text] is null or empty, returns [text].
  /// If already encrypted (starts with [prefix]), returns [text] as is.
  String? encryptString(String? text) {
    if (text == null || text.isEmpty) return text;
    if (text.startsWith(prefix)) return text; // already encrypted

    try {
      final iv = enc.IV.fromSecureRandom(16);
      final encrypted = _cipher.encrypt(text, iv: iv);
      return '$prefix${iv.base64}:${encrypted.base64}';
    } catch (e) {
      debugPrint('EncryptionService.encryptString error: $e');
      return text;
    }
  }

  /// Decrypts ciphertext. If [value] is null, empty, or not starting with [prefix],
  /// it is treated as legacy plaintext and returned as-is (backward compatible).
  String? decryptString(dynamic value) {
    if (value == null) return null;
    final text = value.toString();
    if (!text.startsWith(prefix)) {
      return text; // Legacy plaintext
    }

    try {
      final payload = text.substring(prefix.length);
      final parts = payload.split(':');
      if (parts.length != 2) return text;

      final iv = enc.IV.fromBase64(parts[0]);
      final encrypted = enc.Encrypted.fromBase64(parts[1]);
      return _cipher.decrypt(encrypted, iv: iv);
    } catch (e) {
      debugPrint('EncryptionService.decryptString error: $e');
      return text; // Fallback to raw text if decryption fails
    }
  }

  /// Encrypts a number (double/int) to encrypted string format
  String? encryptNum(num? value) {
    if (value == null) return null;
    return encryptString(value.toString());
  }

  /// Decrypts an encrypted string or reads a legacy raw number (double/int)
  double decryptDouble(dynamic value, [double defaultValue = 0.0]) {
    if (value == null) return defaultValue;
    if (value is num) return value.toDouble();

    final text = value.toString();
    if (text.startsWith(prefix)) {
      final decrypted = decryptString(text);
      return double.tryParse(decrypted ?? '') ?? defaultValue;
    }
    return double.tryParse(text) ?? defaultValue;
  }

  /// Decrypts an encrypted string or reads a legacy raw integer
  int decryptInt(dynamic value, [int defaultValue = 0]) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is num) return value.toInt();

    final text = value.toString();
    if (text.startsWith(prefix)) {
      final decrypted = decryptString(text);
      return int.tryParse(decrypted ?? '') ?? defaultValue;
    }
    return int.tryParse(text) ?? defaultValue;
  }
}
