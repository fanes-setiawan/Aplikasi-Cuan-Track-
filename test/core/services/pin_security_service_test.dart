import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuan_track/core/services/encryption_service.dart';
import 'package:cuan_track/core/services/pin_security_service.dart';
import 'package:cuan_track/features/auth/domain/entities/user_entity.dart';
import 'package:cuan_track/features/auth/domain/repositories/auth_repository.dart';
import 'package:cuan_track/features/auth/domain/usecases/get_current_user_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/login_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/login_with_google_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/logout_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/register_usecase.dart';
import 'package:cuan_track/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:cuan_track/features/auth/presentation/pages/change_pin_screen.dart';
import 'package:cuan_track/features/auth/presentation/pages/pin_lock_screen.dart';
import 'package:cuan_track/features/auth/presentation/widgets/pin_recovery_sheet.dart';
import 'package:cuan_track/features/main/presentation/pages/main_screen.dart';

class _InMemorySecureStore implements SecureKeyValueStore {
  final Map<String, String> data = {};
  bool failWrites = false;
  bool failAttemptWrites = false;
  bool corruptReadBack = false;
  int writeCount = 0;

  @override
  Future<String?> read(String key) async {
    if (corruptReadBack && key.startsWith('pin_v2_record_')) {
      return 'corrupted-payload';
    }
    return data[key];
  }

  @override
  Future<void> write(String key, String value) async {
    writeCount++;
    if (failWrites && key.startsWith('pin_v2_record_')) {
      throw Exception('Simulated Keystore/Keychain write failure');
    }
    if (failAttemptWrites && key.startsWith('pin_v2_attempts_')) {
      throw Exception('Simulated Keystore/Keychain attempt write failure');
    }
    data[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    data.remove(key);
  }
}

class _DummyAuthRepo implements AuthRepository {
  @override
  Future<UserEntity?> getCurrentUser() async =>
      const UserEntity(uid: 'user_a', email: 'a@test.id', name: 'A');
  @override
  Future<void> deleteAccount() async {}
  @override
  Future<void> linkGoogleAccount() async {}
  @override
  Future<UserEntity> loginWithEmailPassword(String e, String p) =>
      throw UnimplementedError();
  @override
  Future<UserEntity> loginWithGoogle() => throw UnimplementedError();
  @override
  Future<void> logout() async {}
  @override
  Future<UserEntity> registerWithEmailPassword(String e, String p) =>
      throw UnimplementedError();
  @override
  Future<void> sendPasswordResetEmail(String e) async {}
}

Widget _wrapMainApp({required Widget child}) {
  final repo = _DummyAuthRepo();
  return ScreenUtilInit(
    designSize: const Size(412, 917),
    builder: (context, _) => BlocProvider(
      key: UniqueKey(),
      create: (_) => AuthBloc(
        getCurrentUserUseCase: GetCurrentUserUseCase(repo),
        loginUseCase: LoginUseCase(repo),
        registerUseCase: RegisterUseCase(repo),
        logoutUseCase: LogoutUseCase(repo),
        loginWithGoogleUseCase: LoginWithGoogleUseCase(repo),
        authRepository: repo,
      ),
      child: MaterialApp(
        key: UniqueKey(),
        theme: ThemeData.dark(),
        home: child,
      ),
    ),
  );
}

List<Widget> _stubPages() => const [
  Scaffold(body: Center(child: Text('UNLOCKED_HOME'))),
  Scaffold(body: Center(child: Text('TAB_1'))),
  Scaffold(body: Center(child: Text('TAB_2'))),
  Scaffold(body: Center(child: Text('TAB_3'))),
  Scaffold(body: Center(child: Text('TAB_4'))),
];

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('PinSecurityService — Hardening, Migration & Isolation Unit Tests', () {
    test(
      '1-3. Verifies legacy PIN, migrates to PBKDF2 in secure storage, verifies read-back, then deletes plaintext',
      () async {
        const legacySample = '7391';
        SharedPreferences.setMockInitialValues({
          'userPin': legacySample,
          'pinEnabled': true,
        });
        final store = _InMemorySecureStore();
        final service = PinSecurityService(
          secureStore: store,
          iterations: 1500,
        );

        final res = await service.verifyPin('user_legacy', legacySample);
        expect(res.isSuccess, isTrue);
        expect(res.migratedFromLegacy, isTrue);
        expect(res.migrationDeferred, isFalse);

        // Plaintext legacy PIN MUST be deleted after verified migration
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('userPin'), isNull);

        // Hardened PBKDF2 record MUST exist in secure storage and NOT contain plaintext
        final storedRecord = store.data['pin_v2_record_user_legacy'];
        expect(storedRecord, isNotNull);
        expect(storedRecord!.contains('pbkdf2-hmac-sha256'), isTrue);
        expect(storedRecord.contains(legacySample), isFalse);

        // Second verification uses v2 directly without re-migrating
        final writesBefore = store.writeCount;
        final secondRes = await service.verifyPin('user_legacy', legacySample);
        expect(secondRes.isSuccess, isTrue);
        expect(secondRes.migratedFromLegacy, isFalse);
        expect(store.writeCount, writesBefore);
      },
    );

    test(
      '4. Failed migration (storage write error or read-back mismatch) retains legacy PIN and avoids lockout',
      () async {
        const legacySample = '6482';
        SharedPreferences.setMockInitialValues({
          'userPin': legacySample,
          'pinEnabled': true,
        });
        final store = _InMemorySecureStore()..failWrites = true;
        final service = PinSecurityService(
          secureStore: store,
          iterations: 1500,
        );

        final res = await service.verifyPin('user_legacy', legacySample);
        expect(res.isSuccess, isTrue);
        expect(res.migratedFromLegacy, isFalse);
        expect(res.migrationDeferred, isTrue);

        // Legacy PIN MUST remain untouched so user is never locked out
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('userPin'), isNotNull);

        // Also test corrupt read-back: still retains legacy PIN
        store
          ..failWrites = false
          ..corruptReadBack = true;
        final res2 = await service.verifyPin('user_legacy', legacySample);
        expect(res2.isSuccess, isTrue);
        expect(res2.migratedFromLegacy, isFalse);
        expect(prefs.getString('userPin'), isNotNull);
      },
    );

    test(
      '5. Default PIN 1234 is NEVER accepted when no PIN is configured',
      () async {
        SharedPreferences.setMockInitialValues({'pinEnabled': true});
        final store = _InMemorySecureStore();
        final service = PinSecurityService(
          secureStore: store,
          iterations: 1500,
        );

        final res = await service.verifyPin('user_no_pin', '1234');
        expect(res.isSuccess, isFalse);
        expect(res.status, PinVerifyStatus.missingPin);

        // Biometric must also NOT bypass missing PIN when pinEnabled == true
        await service.setBiometricEnabled('user_no_pin', true);
        expect(await service.canUseBiometricUnlock('user_no_pin'), isFalse);
      },
    );

    test(
      '6-7. Five wrong PIN attempts trigger persistent cooldown and block biometric bypass',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = _InMemorySecureStore();
        var currentTime = DateTime(2026, 12, 27, 12, 0, 0);
        final service = PinSecurityService(
          secureStore: store,
          iterations: 1500,
          nowProvider: () => currentTime,
        );

        expect(await service.setPin('u_rate', '9517'), isTrue);
        await service.setBiometricEnabled('u_rate', true);
        expect(await service.canUseBiometricUnlock('u_rate'), isTrue);

        for (int attempt = 1; attempt <= 4; attempt++) {
          final r = await service.verifyPin('u_rate', '0000');
          expect(r.status, PinVerifyStatus.invalid);
          expect(r.remainingAttempts, 5 - attempt);
        }

        // 5th wrong attempt triggers cooldown (30s)
        final locked = await service.verifyPin('u_rate', '0000');
        expect(locked.status, PinVerifyStatus.lockedOut);
        expect(locked.cooldownRemaining.inSeconds, 30);

        // Even the correct PIN and biometric are rejected during active cooldown
        final blockedCorrect = await service.verifyPin('u_rate', '9517');
        expect(blockedCorrect.status, PinVerifyStatus.lockedOut);
        expect(await service.canUseBiometricUnlock('u_rate'), isFalse);

        // Simulate app restart (new PinSecurityService instance using same store)
        final restartedService = PinSecurityService(
          secureStore: store,
          iterations: 1500,
          nowProvider: () => currentTime.add(const Duration(seconds: 10)),
        );
        final stillLocked = await restartedService.verifyPin('u_rate', '9517');
        expect(stillLocked.status, PinVerifyStatus.lockedOut);
        expect(stillLocked.cooldownRemaining.inSeconds, 20);

        // After cooldown expires, correct PIN succeeds
        currentTime = currentTime.add(const Duration(seconds: 31));
        final unlocked = await service.verifyPin('u_rate', '9517');
        expect(unlocked.isSuccess, isTrue);
        expect(await service.canUseBiometricUnlock('u_rate'), isTrue);
      },
    );

    test(
      '11. Account switching isolates PIN and biometric settings between User A and User B',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = _InMemorySecureStore();
        final service = PinSecurityService(
          secureStore: store,
          iterations: 1500,
        );

        // User A configures PIN and biometric
        expect(await service.setPin('user_a', '2468'), isTrue);
        await service.setBiometricEnabled('user_a', true);

        // User B logs in on the same device -> must NOT inherit User A's PIN or biometric
        expect(await service.isPinEnabled('user_b'), isFalse);
        expect(await service.isBiometricEnabled('user_b'), isFalse);
        expect(await service.hasConfiguredPin('user_b'), isFalse);
        final wrongCross = await service.verifyPin('user_b', '2468');
        expect(wrongCross.status, PinVerifyStatus.missingPin);

        // User B configures a different PIN
        expect(await service.setPin('user_b', '1357'), isTrue);

        // Switching back to User A keeps User A's PIN & biometric intact
        expect(await service.isPinEnabled('user_a'), isTrue);
        expect(await service.isBiometricEnabled('user_a'), isTrue);
        expect((await service.verifyPin('user_a', '2468')).isSuccess, isTrue);
        expect((await service.verifyPin('user_a', '1357')).isSuccess, isFalse);
        expect((await service.verifyPin('user_b', '1357')).isSuccess, isTrue);
      },
    );

    test(
      '13. Financial encryption format enc:v1 remains completely untouched',
      () {
        final enc = EncryptionService.instance;
        final cipher = enc.encryptString('Transaksi Gaji');
        expect(cipher, isNotNull);
        expect(cipher!.startsWith('enc:v1:'), isTrue);
        expect(enc.decryptString(cipher), 'Transaksi Gaji');
      },
    );
  });

  group('MainScreen + PinLockScreen + Forgot PIN Widget Integration Tests', () {
    testWidgets(
      '7-8 & 12. Valid PIN unlocks MainScreen, wrong PIN resets input, failed biometric stays locked, cooldown persists across reopen',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final store = _InMemorySecureStore();
        final fixedNow = DateTime(2026, 12, 27, 15, 0, 0);
        final service = PinSecurityService(
          secureStore: store,
          iterations: 1500,
          nowProvider: () => fixedNow,
        );
        await service.setPin('user_a', '2580');
        await service.setBiometricEnabled('user_a', true);

        await tester.pumpWidget(
          _wrapMainApp(
            child: MainScreen(
              pinSecurityServiceOverride: service,
              userIdOverride: 'user_a',
              biometricAuthenticateOverride: ({required reason}) async => false,
              pagesOverride: _stubPages(),
              enableAiChatOverride: false,
              skipShareInit: true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(PinLockScreen), findsOneWidget);

        // Failed biometric MUST NOT unlock
        await tester.ensureVisible(find.byIcon(Icons.fingerprint_rounded));
        await tester.tap(find.byIcon(Icons.fingerprint_rounded));
        await tester.pump();
        expect(find.byType(PinLockScreen), findsOneWidget);
        expect(
          find.textContaining('Verifikasi biometrik gagal'),
          findsOneWidget,
        );

        // Wrong PIN 5 times -> auto resets digits & enters cooldown
        for (int attempt = 0; attempt < 5; attempt++) {
          for (int i = 0; i < 4; i++) {
            await tester.ensureVisible(find.text('1'));
            await tester.tap(find.text('1'));
            await tester.pump();
          }
          await tester.pump(const Duration(milliseconds: 100));
        }

        expect(find.textContaining('Terlalu banyak percobaan'), findsOneWidget);

        // Reopen MainScreen -> cooldown MUST still be active!
        await tester.pumpWidget(
          _wrapMainApp(
            child: MainScreen(
              pinSecurityServiceOverride: service,
              userIdOverride: 'user_a',
              pagesOverride: _stubPages(),
              enableAiChatOverride: false,
              skipShareInit: true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.textContaining('Terlalu banyak percobaan'), findsOneWidget);

        // Advance time past cooldown -> valid PIN unlocks MainScreen
        final unlockedService = PinSecurityService(
          secureStore: store,
          iterations: 1500,
          nowProvider: () => fixedNow.add(const Duration(seconds: 40)),
        );
        await tester.pumpWidget(
          _wrapMainApp(
            child: MainScreen(
              pinSecurityServiceOverride: unlockedService,
              userIdOverride: 'user_a',
              pagesOverride: _stubPages(),
              enableAiChatOverride: false,
              skipShareInit: true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        for (final d in ['2', '5', '8', '0']) {
          await tester.ensureVisible(find.text(d));
          await tester.tap(find.text(d));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(PinLockScreen), findsNothing);
        expect(find.text('UNLOCKED_HOME'), findsOneWidget);
      },
    );

    testWidgets(
      '9-10. Forgot PIN requires re-authentication; failed reauth stays locked; success resets PIN and invalidates old PIN',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final store = _InMemorySecureStore();
        final service = PinSecurityService(
          secureStore: store,
          iterations: 1500,
        );
        await service.setPin('user_a', '1111');

        bool allowReauth = false;

        await tester.pumpWidget(
          _wrapMainApp(
            child: MainScreen(
              pinSecurityServiceOverride: service,
              userIdOverride: 'user_a',
              forgotPinReauthOverride: (ctx) => PinRecoverySheet.show(
                ctx,
                emailOverride: 'a@test.id',
                hasPasswordProviderOverride: true,
                hasGoogleProviderOverride: false,
                reauthenticateWithPasswordOverride: (pw) async =>
                    allowReauth ? null : 'Password akun tidak sesuai.',
              ),
              pagesOverride: _stubPages(),
              enableAiChatOverride: false,
              skipShareInit: true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // 1. Failed re-authentication keeps app locked
        await tester.ensureVisible(find.text('Lupa PIN?'));
        await tester.tap(find.text('Lupa PIN?'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Pemulihan PIN'), findsOneWidget);
        await tester.enterText(find.byType(TextFormField), 'wrong-pass');
        await tester.tap(find.text('Verifikasi Identitas'));
        await tester.pump();
        expect(find.text('Password akun tidak sesuai.'), findsOneWidget);

        // Cancel recovery sheet -> app remains locked
        await tester.ensureVisible(find.text('Batal'));
        await tester.tap(find.text('Batal'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(PinLockScreen), findsOneWidget);

        // 2. Successful re-authentication opens ChangePinScreen, sets new PIN & invalidates old PIN
        allowReauth = true;
        await tester.ensureVisible(find.text('Lupa PIN?'));
        await tester.tap(find.text('Lupa PIN?'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.enterText(find.byType(TextFormField), 'valid-pass');
        await tester.tap(find.text('Verifikasi Identitas'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(ChangePinScreen), findsOneWidget);

        // Enter new PIN twice (4 taps of '9' + 4 taps of '9')
        for (int i = 0; i < 8; i++) {
          await tester.ensureVisible(find.text('9'));
          await tester.tap(find.text('9'));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(PinLockScreen), findsNothing);
        expect(find.text('UNLOCKED_HOME'), findsOneWidget);

        // Old PIN MUST no longer be valid; new PIN MUST succeed
        expect((await service.verifyPin('user_a', '1111')).isSuccess, isFalse);
        expect((await service.verifyPin('user_a', '9999')).isSuccess, isTrue);
      },
    );
  });

  group('Tahap 12.2 — H1, H2, M1, M2 & L2 Hardening Verification Tests', () {
    test(
      'H2 (L2.5 & L2.6): Partial secure storage write failure still enforces cooldown and stale secure state cannot defeat stricter fallback',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = _InMemorySecureStore();
        final now = DateTime(2026, 12, 27, 16, 0, 0);
        final service = PinSecurityService(
          secureStore: store,
          iterations: 1500,
          nowProvider: () => now,
        );

        expect(await service.setPin('u_h2', '8642'), isTrue);

        // Attempts 1 & 2 succeed writing to secure storage (stale secure record has failedCount=2)
        for (int i = 0; i < 2; i++) {
          final r = await service.verifyPin('u_h2', '0000');
          expect(r.status, PinVerifyStatus.invalid);
        }
        expect(store.data['pin_v2_attempts_u_h2'], isNotNull);

        // Now simulate Keystore/Keychain write outage for attempts 3, 4, 5
        store.failAttemptWrites = true;
        final r3 = await service.verifyPin('u_h2', '0000');
        expect(r3.status, PinVerifyStatus.invalid);
        expect(r3.remainingAttempts, 2);

        final r4 = await service.verifyPin('u_h2', '0000');
        expect(r4.status, PinVerifyStatus.invalid);
        expect(r4.remainingAttempts, 1);

        // Attempt 5 MUST trigger cooldown even though secure storage still holds stale failedCount=2
        final r5 = await service.verifyPin('u_h2', '0000');
        expect(r5.status, PinVerifyStatus.lockedOut);
        expect(r5.cooldownRemaining.inSeconds, 30);

        // Even with stale secure storage still returning failedCount=2, correct PIN MUST be blocked
        final blocked = await service.verifyPin('u_h2', '8642');
        expect(blocked.status, PinVerifyStatus.lockedOut);

        // Conversely, clearing/weakening SharedPreferences fallback CANNOT downgrade a stricter secure-storage cooldown
        store.failAttemptWrites = false;
        // Trigger reconciliation back into secure storage
        expect(
          (await service.getCooldownRemaining('u_h2')).inSeconds,
          greaterThan(0),
        );
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('sec_pin_attempts_fb_u_h2');
        final stillBlocked = await service.verifyPin('u_h2', '8642');
        expect(stillBlocked.status, PinVerifyStatus.lockedOut);
      },
    );

    test(
      'M1 (L2.7 & L2.8): Corrupted v2 PIN record returns hasConfiguredPin=false, blocks biometric, and is NOT auto-deleted',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = _InMemorySecureStore();
        final service = PinSecurityService(
          secureStore: store,
          iterations: 1500,
        );

        await service.setPinEnabled('u_corrupt', true);
        await service.setBiometricEnabled('u_corrupt', true);
        store.data['pin_v2_record_u_corrupt'] = '{not-valid-v2-json}';

        expect(await service.hasConfiguredPin('u_corrupt'), isFalse);
        expect(await service.canUseBiometricUnlock('u_corrupt'), isFalse);

        // Corrupted record must NOT be silently deleted without safe recovery
        expect(
          store.data['pin_v2_record_u_corrupt'],
          equals('{not-valid-v2-json}'),
        );

        // Safe recovery via setPin replaces corrupted record and re-enables verification
        expect(await service.setPin('u_corrupt', '3579'), isTrue);
        expect(await service.hasConfiguredPin('u_corrupt'), isTrue);
        expect(await service.canUseBiometricUnlock('u_corrupt'), isTrue);
        expect((await service.verifyPin('u_corrupt', '3579')).isSuccess, true);
      },
    );

    testWidgets(
      'H1 (L2.1-L2.4): Multi-provider sheet shows both methods; Google cancel/null-token/mismatch stay locked; valid Google re-auth opens ChangePinScreen',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final store = _InMemorySecureStore();
        final service = PinSecurityService(
          secureStore: store,
          iterations: 1500,
        );
        await service.setPin('user_g', '1212');

        GoogleReauthPayload? nextPayload;
        bool throwUserMismatch = false;
        bool credentialVerifierCalled = false;

        await tester.pumpWidget(
          _wrapMainApp(
            child: MainScreen(
              pinSecurityServiceOverride: service,
              userIdOverride: 'user_g',
              forgotPinReauthOverride: (ctx) => PinRecoverySheet.show(
                ctx,
                emailOverride: 'user@cuantrack.id',
                hasPasswordProviderOverride: true,
                hasGoogleProviderOverride: true,
                googleTokenFetcherOverride: () async => nextPayload,
                googleCredentialReauthOverride: (payload) async {
                  credentialVerifierCalled = true;
                  if (throwUserMismatch) {
                    throw FirebaseAuthException(code: 'user-mismatch');
                  }
                },
              ),
              pagesOverride: _stubPages(),
              enableAiChatOverride: false,
              skipShareInit: true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // Open recovery sheet -> BOTH password and Google options must appear
        await tester.ensureVisible(find.text('Lupa PIN?'));
        await tester.tap(find.text('Lupa PIN?'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Verifikasi Identitas'), findsOneWidget);
        expect(find.text('Verifikasi Google'), findsOneWidget);

        // Case A: User cancels Google Sign-In (payload == null) -> stays locked
        nextPayload = null;
        await tester.ensureVisible(find.text('Verifikasi Google'));
        await tester.tap(find.text('Verifikasi Google'));
        await tester.pump();
        expect(find.text('Verifikasi Google dibatalkan.'), findsOneWidget);
        expect(credentialVerifierCalled, isFalse);

        // Case B: Null Google tokens -> rejected safely without calling credential reauth
        nextPayload = const GoogleReauthPayload(
          email: 'user@cuantrack.id',
          idToken: null,
          accessToken: null,
        );
        await tester.tap(find.text('Verifikasi Google'));
        await tester.pump();
        expect(
          find.textContaining('Token autentikasi Google tidak tersedia'),
          findsOneWidget,
        );
        expect(credentialVerifierCalled, isFalse);

        // Case C: FirebaseAuthException('user-mismatch') -> rejected & stays locked
        nextPayload = const GoogleReauthPayload(
          email: 'user@cuantrack.id',
          idToken: 'fake-id-token',
          accessToken: 'fake-access-token',
        );
        throwUserMismatch = true;
        await tester.tap(find.text('Verifikasi Google'));
        await tester.pump();
        expect(credentialVerifierCalled, isTrue);
        expect(
          find.text('Akun Google tidak cocok dengan akun yang sedang aktif.'),
          findsOneWidget,
        );

        // Case D: Valid Google re-authentication -> opens ChangePinScreen & unlocks after new PIN
        throwUserMismatch = false;
        await tester.tap(find.text('Verifikasi Google'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(ChangePinScreen), findsOneWidget);
        for (int i = 0; i < 8; i++) {
          await tester.ensureVisible(find.text('7'));
          await tester.tap(find.text('7'));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(PinLockScreen), findsNothing);
        expect(find.text('UNLOCKED_HOME'), findsOneWidget);
        expect((await service.verifyPin('user_g', '1212')).isSuccess, isFalse);
        expect((await service.verifyPin('user_g', '7777')).isSuccess, isTrue);
      },
    );

    testWidgets(
      'M2 (L2.9): Delayed paused/resumed lifecycle events during biometric unlock do NOT re-lock MainScreen',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final store = _InMemorySecureStore();
        final service = PinSecurityService(
          secureStore: store,
          iterations: 1500,
        );
        await service.setPin('user_bio', '4321');
        await service.setBiometricEnabled('user_bio', true);
        await service.setAutoLockDuration('user_bio', 'Segera');

        await tester.pumpWidget(
          _wrapMainApp(
            child: MainScreen(
              pinSecurityServiceOverride: service,
              userIdOverride: 'user_bio',
              biometricAuthenticateOverride: ({required reason}) async {
                // Simulate OS BiometricPrompt causing paused lifecycle state
                tester.binding.handleAppLifecycleStateChanged(
                  AppLifecycleState.paused,
                );
                return true;
              },
              pagesOverride: _stubPages(),
              enableAiChatOverride: false,
              skipShareInit: true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(PinLockScreen), findsOneWidget);

        // Unlock via biometric
        await tester.ensureVisible(find.byIcon(Icons.fingerprint_rounded));
        await tester.tap(find.byIcon(Icons.fingerprint_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(PinLockScreen), findsNothing);
        expect(find.text('UNLOCKED_HOME'), findsOneWidget);

        // Delayed resumed event from OS BiometricPrompt MUST NOT re-lock app
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(PinLockScreen), findsNothing);
        expect(find.text('UNLOCKED_HOME'), findsOneWidget);
      },
    );
  });
}
