import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Platform secure storage abstraction for Keychain (iOS) / Keystore (Android).
abstract class SecureKeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureKeyValueStore implements SecureKeyValueStore {
  final FlutterSecureStorage _storage;

  const FlutterSecureKeyValueStore([
    this._storage = const FlutterSecureStorage(
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    ),
  ]);

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

enum PinVerifyStatus { success, invalid, lockedOut, missingPin, storageError }

class PinVerifyResult {
  final PinVerifyStatus status;
  final int remainingAttempts;
  final Duration cooldownRemaining;
  final bool migratedFromLegacy;
  final bool migrationDeferred;

  const PinVerifyResult({
    required this.status,
    this.remainingAttempts = 0,
    this.cooldownRemaining = Duration.zero,
    this.migratedFromLegacy = false,
    this.migrationDeferred = false,
  });

  bool get isSuccess => status == PinVerifyStatus.success;
}

class _AttemptState {
  final int failedCount;
  final int cooldownUntilMs;
  final int lockoutTier;

  const _AttemptState({
    this.failedCount = 0,
    this.cooldownUntilMs = 0,
    this.lockoutTier = 0,
  });

  Map<String, dynamic> toJson() => {
    'failedCount': failedCount,
    'cooldownUntilMs': cooldownUntilMs,
    'lockoutTier': lockoutTier,
  };

  factory _AttemptState.fromJson(Map<String, dynamic> map) {
    return _AttemptState(
      failedCount: (map['failedCount'] as num?)?.toInt() ?? 0,
      cooldownUntilMs: (map['cooldownUntilMs'] as num?)?.toInt() ?? 0,
      lockoutTier: (map['lockoutTier'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Hardened per-account PIN & local lock security service.
///
/// - Uses PBKDF2-HMAC-SHA256 with unique 16-byte cryptographic salt.
/// - Stores PIN hashes and persistent rate-limit counters in platform secure storage.
/// - Isolates PIN, biometric, and auto-lock preferences per Firebase Auth `uid`.
/// - Safely migrates legacy plaintext `SharedPreferences('userPin')` ONLY after
///   verifying read-back from secure storage (zero lockout on failure).
/// - Never falls back to any hardcoded default PIN (e.g. '1234').
/// - Never logs or exposes PIN values.
class PinSecurityService {
  static const int maxFailedAttempts = 5;
  static const int defaultPbkdf2Iterations = 100000;
  static const int _saltByteLength = 16;
  static const int _derivedKeyByteLength = 32;

  // Legacy global SharedPreferences keys (read-only fallback for migration).
  static const String legacyUserPinKey = 'userPin';
  static const String legacyPinEnabledKey = 'pinEnabled';
  static const String legacyBiometricEnabledKey = 'biometricEnabled';
  static const String legacyAutoLockKey = 'autoLockDuration';

  // Account-ownership claim key for legacy preferences so Account B never
  // inherits Account A's legacy settings on a shared device.
  static const String _legacyClaimedUidKey = 'sec_legacy_claimed_uid';

  static final PinSecurityService instance = PinSecurityService();

  final SecureKeyValueStore _secureStore;
  final int _iterations;
  final DateTime Function() _nowProvider;

  PinSecurityService({
    SecureKeyValueStore? secureStore,
    int iterations = defaultPbkdf2Iterations,
    DateTime Function()? nowProvider,
  }) : _secureStore = secureStore ?? const FlutterSecureKeyValueStore(),
       _iterations = iterations,
       _nowProvider = nowProvider ?? DateTime.now;

  static String _pinRecordKey(String uid) => 'pin_v2_record_$uid';
  static String _attemptStateKey(String uid) => 'pin_v2_attempts_$uid';
  static String _attemptFallbackPrefsKey(String uid) =>
      'sec_pin_attempts_fb_$uid';
  static String _pinEnabledKey(String uid) => 'sec_pin_enabled_$uid';
  static String _biometricEnabledKey(String uid) => 'sec_bio_enabled_$uid';
  static String _autoLockKey(String uid) => 'sec_autolock_$uid';

  /// Escalating non-permanent cooldown durations after consecutive 5-fail cycles.
  static Duration cooldownForTier(int tier) {
    if (tier <= 1) return const Duration(seconds: 30);
    if (tier == 2) return const Duration(seconds: 60);
    return const Duration(seconds: 180);
  }

  /// Checks whether the legacy global keys belong to [uid] (either unclaimed or
  /// previously claimed by [uid]).
  Future<bool> _canUseLegacyForUser(SharedPreferences prefs, String uid) async {
    final claimed = prefs.getString(_legacyClaimedUidKey);
    if (claimed != null && claimed.isNotEmpty) {
      return claimed == uid;
    }
    final hasAnyLegacy =
        prefs.containsKey(legacyUserPinKey) ||
        prefs.containsKey(legacyPinEnabledKey) ||
        prefs.containsKey(legacyBiometricEnabledKey) ||
        prefs.containsKey(legacyAutoLockKey);
    if (hasAnyLegacy) {
      await prefs.setString(_legacyClaimedUidKey, uid);
      return true;
    }
    return false;
  }

  Future<bool> isPinEnabled(String uid) async {
    if (uid.isEmpty) return false;
    final prefs = await SharedPreferences.getInstance();
    final scoped = prefs.getBool(_pinEnabledKey(uid));
    if (scoped != null) return scoped;

    if (await _canUseLegacyForUser(prefs, uid)) {
      return prefs.getBool(legacyPinEnabledKey) ?? false;
    }
    return false;
  }

  Future<void> setPinEnabled(String uid, bool enabled) async {
    if (uid.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pinEnabledKey(uid), enabled);
  }

  Future<bool> isBiometricEnabled(String uid) async {
    if (uid.isEmpty) return false;
    final prefs = await SharedPreferences.getInstance();
    final scoped = prefs.getBool(_biometricEnabledKey(uid));
    if (scoped != null) return scoped;

    if (await _canUseLegacyForUser(prefs, uid)) {
      return prefs.getBool(legacyBiometricEnabledKey) ?? false;
    }
    return false;
  }

  Future<void> setBiometricEnabled(String uid, bool enabled) async {
    if (uid.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_biometricEnabledKey(uid), enabled);
  }

  Future<String> getAutoLockDuration(String uid) async {
    if (uid.isEmpty) return 'Segera';
    final prefs = await SharedPreferences.getInstance();
    final scoped = prefs.getString(_autoLockKey(uid));
    if (scoped != null) return scoped;

    if (await _canUseLegacyForUser(prefs, uid)) {
      return prefs.getString(legacyAutoLockKey) ?? 'Segera';
    }
    return 'Segera';
  }

  Future<void> setAutoLockDuration(String uid, String duration) async {
    if (uid.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_autoLockKey(uid), duration);
  }

  /// Returns true if [uid] has a valid hardened v2 PIN record OR an owned
  /// legacy PIN. Corrupted or unparseable v2 records are NOT treated as valid
  /// and are NOT automatically deleted/overwritten (user recovers safely via
  /// Firebase re-authentication).
  Future<bool> hasConfiguredPin(String uid) async {
    if (uid.isEmpty) return false;
    try {
      final record = await _secureStore.read(_pinRecordKey(uid));
      if (record != null &&
          record.isNotEmpty &&
          _isValidV2RecordFormat(record)) {
        return true;
      }
    } catch (_) {
      // Fall through to legacy check so storage outage doesn't falsely hide legacy PIN.
    }

    final prefs = await SharedPreferences.getInstance();
    if (await _canUseLegacyForUser(prefs, uid)) {
      final legacyPin = prefs.getString(legacyUserPinKey);
      return legacyPin != null && legacyPin.isNotEmpty;
    }
    return false;
  }

  /// Returns true if app lock should be enforced for [uid].
  Future<bool> shouldLockApp(String uid) async {
    if (uid.isEmpty) return false;
    final pinOn = await isPinEnabled(uid);
    final bioOn = await isBiometricEnabled(uid);
    return pinOn || bioOn;
  }

  /// Returns active cooldown remaining for [uid], or [Duration.zero] if none.
  Future<Duration> getCooldownRemaining(String uid) async {
    if (uid.isEmpty) return Duration.zero;
    final state = await _readAttemptState(uid);
    final nowMs = _nowProvider().millisecondsSinceEpoch;
    if (state.cooldownUntilMs > nowMs) {
      return Duration(milliseconds: state.cooldownUntilMs - nowMs);
    }
    return Duration.zero;
  }

  /// Returns true only when biometric unlock is permitted for [uid]:
  /// - Biometric must be enabled for [uid].
  /// - Account must NOT be in an active PIN cooldown (prevents rate-limit bypass).
  /// - If PIN lock is also enabled, a valid PIN must actually exist (prevents
  ///   bypassing inconsistent/corrupted PIN state).
  Future<bool> canUseBiometricUnlock(String uid) async {
    if (uid.isEmpty) return false;
    final bioOn = await isBiometricEnabled(uid);
    if (!bioOn) return false;

    final cooldown = await getCooldownRemaining(uid);
    if (cooldown > Duration.zero) return false;

    final pinOn = await isPinEnabled(uid);
    if (pinOn && !await hasConfiguredPin(uid)) {
      return false;
    }
    return true;
  }

  /// Sets (or replaces) the hardened PIN for [uid], verifies read-back, removes
  /// any legacy plaintext PIN owned by [uid], and resets failed attempts.
  /// Returns `true` only when write + read-back verification succeed.
  Future<bool> setPin(String uid, String pin) async {
    if (uid.isEmpty || pin.length != 4) return false;
    final prefs = await SharedPreferences.getInstance();
    final encoded = _buildV2Record(pin);

    try {
      await _secureStore.write(_pinRecordKey(uid), encoded);
      final readBack = await _secureStore.read(_pinRecordKey(uid));
      if (readBack == null || !_verifyV2Record(pin, readBack)) {
        return false;
      }
    } catch (_) {
      return false;
    }

    await prefs.setBool(_pinEnabledKey(uid), true);

    // Only delete legacy plaintext PIN if it belongs to this account.
    if (await _canUseLegacyForUser(prefs, uid)) {
      await prefs.remove(legacyUserPinKey);
    }

    await _clearAttemptState(uid);
    return true;
  }

  /// Verifies [enteredPin] for [uid] with persistent rate limiting and safe
  /// automatic migration from legacy plaintext `userPin`.
  ///
  /// NEVER falls back to `'1234'` or any default PIN.
  Future<PinVerifyResult> verifyPin(String uid, String enteredPin) async {
    if (uid.isEmpty) {
      return const PinVerifyResult(status: PinVerifyStatus.storageError);
    }

    final nowMs = _nowProvider().millisecondsSinceEpoch;
    final attemptState = await _readAttemptState(uid);
    if (attemptState.cooldownUntilMs > nowMs) {
      return PinVerifyResult(
        status: PinVerifyStatus.lockedOut,
        cooldownRemaining: Duration(
          milliseconds: attemptState.cooldownUntilMs - nowMs,
        ),
      );
    }

    // 1. Check hardened v2 storage first.
    String? v2Record;
    bool secureReadFailed = false;
    try {
      v2Record = await _secureStore.read(_pinRecordKey(uid));
    } catch (_) {
      secureReadFailed = true;
    }

    if (v2Record != null &&
        v2Record.isNotEmpty &&
        _isValidV2RecordFormat(v2Record)) {
      if (_verifyV2Record(enteredPin, v2Record)) {
        await _clearAttemptState(uid);
        return const PinVerifyResult(status: PinVerifyStatus.success);
      }
      return _recordFailure(uid, attemptState, nowMs);
    }

    // 2. No v2 record found — check owned legacy plaintext PIN for safe migration.
    final prefs = await SharedPreferences.getInstance();
    final canUseLegacy = await _canUseLegacyForUser(prefs, uid);
    final legacyPin = canUseLegacy ? prefs.getString(legacyUserPinKey) : null;

    if (legacyPin == null || legacyPin.isEmpty) {
      return PinVerifyResult(
        status: secureReadFailed
            ? PinVerifyStatus.storageError
            : PinVerifyStatus.missingPin,
      );
    }

    // Verify against legacy PIN using constant-time comparison.
    final matchesLegacy = _constantTimeEquals(
      utf8.encode(enteredPin),
      utf8.encode(legacyPin),
    );
    if (!matchesLegacy) {
      return _recordFailure(uid, attemptState, nowMs);
    }

    // 3. Legacy PIN matched — execute atomic-verified migration:
    //    write v2 -> read back -> verify -> ONLY THEN remove legacy plaintext.
    bool migrated = false;
    bool migrationDeferred = false;
    try {
      final encoded = _buildV2Record(enteredPin);
      await _secureStore.write(_pinRecordKey(uid), encoded);
      final readBack = await _secureStore.read(_pinRecordKey(uid));
      if (readBack != null && _verifyV2Record(enteredPin, readBack)) {
        await prefs.setBool(_pinEnabledKey(uid), true);
        await prefs.setString(_legacyClaimedUidKey, uid);
        await prefs.remove(legacyUserPinKey);
        migrated = true;
      } else {
        migrationDeferred = true;
      }
    } catch (_) {
      // Keep legacy PIN intact and do NOT lock out user.
      migrationDeferred = true;
    }

    await _clearAttemptState(uid);
    return PinVerifyResult(
      status: PinVerifyStatus.success,
      migratedFromLegacy: migrated,
      migrationDeferred: migrationDeferred,
    );
  }

  Future<PinVerifyResult> _recordFailure(
    String uid,
    _AttemptState prev,
    int nowMs,
  ) async {
    final nextCount = prev.failedCount + 1;
    if (nextCount >= maxFailedAttempts) {
      final nextTier = prev.lockoutTier + 1;
      final duration = cooldownForTier(nextTier);
      final updated = _AttemptState(
        failedCount: 0,
        cooldownUntilMs: nowMs + duration.inMilliseconds,
        lockoutTier: nextTier,
      );
      await _writeAttemptState(uid, updated);
      return PinVerifyResult(
        status: PinVerifyStatus.lockedOut,
        remainingAttempts: 0,
        cooldownRemaining: duration,
      );
    }

    final updated = _AttemptState(
      failedCount: nextCount,
      cooldownUntilMs: 0,
      lockoutTier: prev.lockoutTier,
    );
    await _writeAttemptState(uid, updated);
    return PinVerifyResult(
      status: PinVerifyStatus.invalid,
      remainingAttempts: maxFailedAttempts - nextCount,
    );
  }

  /// Reads rate-limit attempt state from BOTH platform secure storage and the
  /// non-secret SharedPreferences resilience mirror, always choosing the
  /// STRICTEST state so a stale secure-storage record cannot weaken protection
  /// after a partial write failure (and SharedPreferences cannot downgrade a
  /// stricter secure-storage record).
  ///
  /// Note: SharedPreferences is NOT anti-tamper storage and does not replace
  /// Keychain/Keystore; it serves strictly as an availability mirror when
  /// secure storage encounters transient write failures.
  Future<_AttemptState> _readAttemptState(String uid) async {
    final nowMs = _nowProvider().millisecondsSinceEpoch;
    _AttemptState? secureState;
    _AttemptState? fallbackState;

    try {
      final rawSecure = await _secureStore.read(_attemptStateKey(uid));
      secureState = _parseAttemptState(rawSecure);
    } catch (_) {
      secureState = null;
    }

    final prefs = await SharedPreferences.getInstance();
    final rawFallback = prefs.getString(_attemptFallbackPrefsKey(uid));
    fallbackState = _parseAttemptState(rawFallback);

    final strictest = _pickStricterAttemptState(
      secureState,
      fallbackState,
      nowMs,
    );

    // Best-effort reconcile if one store is lagging behind the stricter state.
    if (strictest != null) {
      final encoded = jsonEncode(strictest.toJson());
      if (secureState == null || !_attemptStatesEqual(secureState, strictest)) {
        try {
          await _secureStore.write(_attemptStateKey(uid), encoded);
        } catch (_) {}
      }
      if (fallbackState == null ||
          !_attemptStatesEqual(fallbackState, strictest)) {
        await prefs.setString(_attemptFallbackPrefsKey(uid), encoded);
      }
      return strictest;
    }

    return const _AttemptState();
  }

  _AttemptState? _parseAttemptState(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return _AttemptState.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  _AttemptState? _pickStricterAttemptState(
    _AttemptState? a,
    _AttemptState? b,
    int nowMs,
  ) {
    if (a == null) return b;
    if (b == null) return a;

    // 1. Preserve the larger cooldownUntilMs whenever any cooldown is active
    //    or differs (prevents a stale zero-cooldown record from clearing cooldown).
    final aActive = a.cooldownUntilMs > nowMs;
    final bActive = b.cooldownUntilMs > nowMs;
    if (aActive || bActive) {
      if (a.cooldownUntilMs != b.cooldownUntilMs) {
        return a.cooldownUntilMs > b.cooldownUntilMs ? a : b;
      }
    }

    // 2. When cooldown is not active on either (or equal), preserve the higher
    //    lockoutTier, then the higher failedCount.
    if (a.lockoutTier != b.lockoutTier) {
      return a.lockoutTier > b.lockoutTier ? a : b;
    }
    if (a.failedCount != b.failedCount) {
      return a.failedCount > b.failedCount ? a : b;
    }
    return a.cooldownUntilMs >= b.cooldownUntilMs ? a : b;
  }

  bool _attemptStatesEqual(_AttemptState a, _AttemptState b) =>
      a.failedCount == b.failedCount &&
      a.cooldownUntilMs == b.cooldownUntilMs &&
      a.lockoutTier == b.lockoutTier;

  Future<void> _writeAttemptState(String uid, _AttemptState state) async {
    final encoded = jsonEncode(state.toJson());
    try {
      await _secureStore.write(_attemptStateKey(uid), encoded);
    } catch (_) {
      // Fallback to SharedPreferences for non-secret rate-limit counter so
      // rate limiting stays persistent even if secure storage fails transiently.
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_attemptFallbackPrefsKey(uid), encoded);
  }

  Future<void> _clearAttemptState(String uid) async {
    try {
      await _secureStore.delete(_attemptStateKey(uid));
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_attemptFallbackPrefsKey(uid));
  }

  String _buildV2Record(String pin) {
    final random = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(_saltByteLength, (_) => random.nextInt(256)),
    );
    final hash = _pbkdf2HmacSha256(
      password: utf8.encode(pin),
      salt: salt,
      iterations: _iterations,
      keyLength: _derivedKeyByteLength,
    );
    return jsonEncode({
      'v': 2,
      'alg': 'pbkdf2-hmac-sha256',
      'iter': _iterations,
      'salt': base64Encode(salt),
      'hash': base64Encode(hash),
    });
  }

  bool _isValidV2RecordFormat(String encodedRecord) {
    try {
      final map = jsonDecode(encodedRecord);
      if (map is! Map<String, dynamic>) return false;
      final iter = (map['iter'] as num?)?.toInt() ?? 0;
      return map['v'] == 2 &&
          map['alg'] == 'pbkdf2-hmac-sha256' &&
          iter >= 1000 &&
          map['salt'] is String &&
          map['hash'] is String;
    } catch (_) {
      return false;
    }
  }

  bool _verifyV2Record(String pin, String encodedRecord) {
    try {
      final map = jsonDecode(encodedRecord) as Map<String, dynamic>;
      if (map['v'] != 2 || map['alg'] != 'pbkdf2-hmac-sha256') return false;
      final iter = (map['iter'] as num?)?.toInt() ?? 0;
      if (iter < 1000) return false;
      final salt = base64Decode(map['salt'] as String);
      final expectedHash = base64Decode(map['hash'] as String);

      final actualHash = _pbkdf2HmacSha256(
        password: utf8.encode(pin),
        salt: salt,
        iterations: iter,
        keyLength: expectedHash.length,
      );
      return _constantTimeEquals(actualHash, expectedHash);
    } catch (_) {
      return false;
    }
  }

  /// Pure RFC 2898 PBKDF2-HMAC-SHA256 implementation.
  static Uint8List _pbkdf2HmacSha256({
    required List<int> password,
    required List<int> salt,
    required int iterations,
    required int keyLength,
  }) {
    final hmac = Hmac(sha256, password);
    const hashLen = 32; // SHA-256 output size in bytes
    final blockCount = (keyLength + hashLen - 1) ~/ hashLen;
    final output = Uint8List(blockCount * hashLen);

    for (int blockIndex = 1; blockIndex <= blockCount; blockIndex++) {
      final blockBytes = Uint8List(salt.length + 4)
        ..setRange(0, salt.length, salt)
        ..[salt.length] = (blockIndex >> 24) & 0xff
        ..[salt.length + 1] = (blockIndex >> 16) & 0xff
        ..[salt.length + 2] = (blockIndex >> 8) & 0xff
        ..[salt.length + 3] = blockIndex & 0xff;

      var u = hmac.convert(blockBytes).bytes;
      final t = Uint8List.fromList(u);

      for (int i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (int j = 0; j < hashLen; j++) {
          t[j] ^= u[j];
        }
      }

      output.setRange((blockIndex - 1) * hashLen, blockIndex * hashLen, t);
    }

    return Uint8List.sublistView(output, 0, keyLength);
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
