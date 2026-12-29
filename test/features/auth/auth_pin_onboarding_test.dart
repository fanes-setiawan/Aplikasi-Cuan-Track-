import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuan_track/core/services/pin_security_service.dart';
import 'package:cuan_track/core/utils/app_helpers.dart';
import 'package:cuan_track/core/widgets/cuan_flow_logo.dart';
import 'package:cuan_track/features/auth/domain/entities/user_entity.dart';
import 'package:cuan_track/features/auth/domain/repositories/auth_repository.dart';
import 'package:cuan_track/features/auth/domain/usecases/get_current_user_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/login_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/login_with_google_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/logout_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/register_usecase.dart';
import 'package:cuan_track/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:cuan_track/features/auth/presentation/bloc/auth_event.dart';
import 'package:cuan_track/features/auth/presentation/pages/change_pin_screen.dart';
import 'package:cuan_track/features/auth/presentation/pages/login_screen.dart';
import 'package:cuan_track/features/auth/presentation/pages/pin_lock_screen.dart';
import 'package:cuan_track/features/auth/presentation/pages/register_screen.dart';
import 'package:cuan_track/features/onboarding/presentation/pages/onboarding_screen.dart';
import 'package:cuan_track/features/profile/presentation/pages/biometric_activation_screen.dart';
import 'package:cuan_track/features/splash/presentation/pages/splash_screen.dart';

class _TestSecureStore implements SecureKeyValueStore {
  final Map<String, String> _map = {};
  @override
  Future<String?> read(String key) async => _map[key];
  @override
  Future<void> write(String key, String value) async => _map[key] = value;
  @override
  Future<void> delete(String key) async => _map.remove(key);
}

class _FakeAuthRepository implements AuthRepository {
  UserEntity? currentUser;
  Future<UserEntity> Function(String email, String password)? loginHandler;
  bool loginCalled = false;
  bool registerCalled = false;
  bool googleLoginCalled = false;
  String? resetPasswordEmail;

  _FakeAuthRepository({this.currentUser, this.loginHandler});

  @override
  Future<UserEntity?> getCurrentUser() async => currentUser;

  @override
  Future<UserEntity> loginWithEmailPassword(
    String email,
    String password,
  ) async {
    loginCalled = true;
    if (loginHandler != null) return loginHandler!(email, password);
    return const UserEntity(uid: 'u1', email: 'u@test.id', name: 'Tester');
  }

  @override
  Future<UserEntity> registerWithEmailPassword(
    String email,
    String password,
  ) async {
    registerCalled = true;
    return const UserEntity(uid: 'u2', email: 'new@test.id', name: 'NewUser');
  }

  @override
  Future<UserEntity> loginWithGoogle() async {
    googleLoginCalled = true;
    return const UserEntity(uid: 'u3', email: 'g@test.id', name: 'GoogleUser');
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    resetPasswordEmail = email;
  }

  @override
  Future<void> logout() async {}

  @override
  Future<void> deleteAccount() async {}

  @override
  Future<void> linkGoogleAccount() async {}
}

AuthBloc _createAuthBloc(_FakeAuthRepository repo, {bool checkStatus = false}) {
  final bloc = AuthBloc(
    getCurrentUserUseCase: GetCurrentUserUseCase(repo),
    loginUseCase: LoginUseCase(repo),
    registerUseCase: RegisterUseCase(repo),
    logoutUseCase: LogoutUseCase(repo),
    loginWithGoogleUseCase: LoginWithGoogleUseCase(repo),
    authRepository: repo,
  );
  if (checkStatus) {
    bloc.add(CheckAuthStatus());
  }
  return bloc;
}

Widget _wrapApp({
  required Widget child,
  _FakeAuthRepository? authRepo,
  bool checkAuthOnStart = false,
}) {
  return ScreenUtilInit(
    designSize: const Size(412, 917),
    builder: (context, _) {
      final app = MaterialApp(
        key: UniqueKey(),
        theme: ThemeData.dark(),
        home: child,
      );
      if (authRepo != null) {
        return BlocProvider(
          key: UniqueKey(),
          create: (_) =>
              _createAuthBloc(authRepo, checkStatus: checkAuthOnStart),
          child: app,
        );
      }
      return app;
    },
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Splash & Onboarding Offline Tests', () {
    testWidgets(
      'SplashScreen plays Connected Motion on crisp white canvas and routes to LoginScreen when unauthenticated',
      (tester) async {
        SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true});
        final repo = _FakeAuthRepository(currentUser: null);

        await tester.pumpWidget(
          _wrapApp(
            authRepo: repo,
            checkAuthOnStart: true,
            child: const SplashScreen(
              maintenanceModeOverride: false,
              skipVersionCheck: true,
              isDarkOverride: false,
            ),
          ),
        );

        // Mid-animation (~1000ms): still on SplashScreen with white canvas & Rose Pink CuanFlowLogo
        await tester.pump(const Duration(milliseconds: 1000));
        expect(find.byType(SplashScreen), findsOneWidget);
        expect(find.byKey(const Key('splash_cuan_flow_logo')), findsOneWidget);
        final lightLogo = tester.widget<CuanFlowLogo>(
          find.byKey(const Key('splash_cuan_flow_logo')),
        );
        expect(lightLogo.variant, CuanFlowLogoVariant.rosePink);
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        expect(scaffold.backgroundColor, CuanFlowColors.white);

        // Complete 2200ms Connected Motion + route transition
        await tester.pump(const Duration(milliseconds: 1300));
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.byType(LoginScreen), findsOneWidget);
      },
    );

    testWidgets(
      'SplashScreen adapts to Dark Mode (#111315 + darkSurface logo) and Snackbar renders theme-aware CuanFlowLogo',
      (tester) async {
        SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true});
        final repo = _FakeAuthRepository(currentUser: null);

        await tester.pumpWidget(
          _wrapApp(
            authRepo: repo,
            checkAuthOnStart: true,
            child: const SplashScreen(
              maintenanceModeOverride: false,
              skipVersionCheck: true,
              isDarkOverride: true,
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 1000));
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        expect(scaffold.backgroundColor, CuanFlowColors.darkSplashBg);
        final logo = tester.widget<CuanFlowLogo>(
          find.byKey(const Key('splash_cuan_flow_logo')),
        );
        expect(logo.variant, CuanFlowLogoVariant.darkSurface);

        // Verify AppHelpers.showSnackBar renders CuanFlowLogo (no old Image.asset)
        await tester.pumpWidget(
          _wrapApp(
            child: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () =>
                      AppHelpers.showSnackBar(context, 'Berhasil disimpan'),
                  child: const Text('Trigger'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Trigger'));
        await tester.pump();
        expect(find.text('Berhasil disimpan'), findsOneWidget);
        expect(find.byType(CuanFlowLogo), findsOneWidget);
        expect(find.byType(Image), findsNothing);
      },
    );

    testWidgets(
      'SplashScreen routes to authenticated destination when user is signed in',
      (tester) async {
        SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true});
        final repo = _FakeAuthRepository(
          currentUser: const UserEntity(
            uid: 'u1',
            email: 'u@test.id',
            name: 'Tester',
          ),
        );

        await tester.pumpWidget(
          _wrapApp(
            authRepo: repo,
            checkAuthOnStart: true,
            child: const SplashScreen(
              maintenanceModeOverride: false,
              skipVersionCheck: true,
              authenticatedDestinationOverride: Scaffold(
                body: Center(child: Text('HOME_DEST')),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 2300));
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('HOME_DEST'), findsOneWidget);
      },
    );

    testWidgets(
      'SplashScreen respects reduced motion and CuanFlowLogo renders all variants cleanly',
      (tester) async {
        SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true});
        final repo = _FakeAuthRepository(currentUser: null);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(412, 917),
              disableAnimations: true,
            ),
            child: _wrapApp(
              authRepo: repo,
              checkAuthOnStart: true,
              child: const SplashScreen(
                maintenanceModeOverride: false,
                skipVersionCheck: true,
              ),
            ),
          ),
        );

        // With reduced motion enabled, routes immediately without 2200ms wait
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(LoginScreen), findsOneWidget);

        // Verify all CuanFlowLogo variants + CuanFlowBrandHeader render cleanly
        await tester.pumpWidget(
          _wrapApp(
            child: const Scaffold(
              body: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CuanFlowLogo(size: 48, variant: CuanFlowLogoVariant.color),
                  CuanFlowLogo(size: 48, variant: CuanFlowLogoVariant.white),
                  CuanFlowLogo(size: 48, variant: CuanFlowLogoVariant.dark),
                  CuanFlowLogo(size: 64, progress: 0.5),
                  CuanFlowLogo(size: 64, progress: 0.72),
                  CuanFlowBrandHeader(uppercase: true),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(CuanFlowLogo), findsNWidgets(6));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'OnboardingScreen renders 3 CUAN FLOW slides cleanly, respects reduced motion, and persists hasSeenOnboarding',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final repo = _FakeAuthRepository(currentUser: null);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              textScaler: TextScaler.linear(1.15),
              disableAnimations: true,
            ),
            child: _wrapApp(authRepo: repo, child: const OnboardingScreen()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // Slide 1 — Smart Capture
        expect(find.text('Smart Capture'), findsOneWidget);
        expect(
          find.text('Semua transaksi, cukup satu aplikasi'),
          findsOneWidget,
        );
        expect(find.text('Bot Anggaran Cerdas'), findsNothing);
        expect(find.text('Lewati'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Advance to Slide 2 — Smart Import
        await tester.tap(find.text('Lanjut'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Smart Import'), findsOneWidget);
        expect(
          find.text('Teruskan bukti transfer dengan mudah'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // Advance to Slide 3 — Personal Finance
        await tester.tap(find.text('Lanjut'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Personal Finance'), findsOneWidget);
        expect(
          find.text('Keuangan lebih terarah bersama asistenmu'),
          findsOneWidget,
        );
        expect(find.text('Asisten Keuangan'), findsOneWidget);
        expect(find.text('Mulai'), findsOneWidget);
        expect(find.text('Lewati'), findsNothing);
        expect(tester.takeException(), isNull);

        // Tap Mulai -> persists hasSeenOnboarding and opens LoginScreen
        await tester.tap(find.text('Mulai'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('hasSeenOnboarding'), isTrue);
        expect(find.byType(LoginScreen), findsOneWidget);
      },
    );

    testWidgets(
      'OnboardingScreen persists hasSeenOnboarding on Lewati and opens LoginScreen',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final repo = _FakeAuthRepository(currentUser: null);

        await tester.pumpWidget(
          _wrapApp(authRepo: repo, child: const OnboardingScreen()),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Lewati'), findsOneWidget);

        await tester.tap(find.text('Lewati'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('hasSeenOnboarding'), isTrue);
        expect(find.byType(LoginScreen), findsOneWidget);
      },
    );
  });

  group('Login & Register Offline Validation & Auth Flow Tests', () {
    testWidgets(
      'LoginScreen validates empty fields, renders loading/error states, and handles forgot password',
      (tester) async {
        final completer = Completer<UserEntity>();
        final repo = _FakeAuthRepository(
          loginHandler: (email, pass) => completer.future,
        );

        await tester.pumpWidget(
          _wrapApp(
            authRepo: repo,
            child: const LoginScreen(
              authenticatedDestinationOverride: Scaffold(
                body: Center(child: Text('AUTH_OK')),
              ),
            ),
          ),
        );
        await tester.pump();

        // Empty submit shows validation snackbar without calling login
        await tester.ensureVisible(find.text('Masuk'));
        await tester.tap(find.text('Masuk'));
        await tester.pump();
        expect(repo.loginCalled, isFalse);
        expect(
          find.text('Email dan password tidak boleh kosong'),
          findsOneWidget,
        );

        // Fill form and submit -> enters loading state
        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), 'tester@cuantrack.id');
        await tester.enterText(fields.at(1), 'secret-sample');
        await tester.tap(find.text('Masuk'));
        await tester.pump();

        expect(repo.loginCalled, isTrue);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        // Fail login -> renders error card
        completer.completeError(Exception('Kredensial tidak valid'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Kredensial tidak valid'), findsWidgets);

        // Open Forgot Password dialog & submit reset
        await tester.ensureVisible(find.text('Lupa Password?'));
        await tester.tap(find.text('Lupa Password?'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Reset Password'), findsOneWidget);
        await tester.tap(find.text('Kirim'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(repo.resetPasswordEmail, 'tester@cuantrack.id');
      },
    );

    testWidgets(
      'RegisterScreen validates empty/mismatch passwords and dispatches RegisterEvent',
      (tester) async {
        final repo = _FakeAuthRepository();

        await tester.pumpWidget(
          _wrapApp(
            authRepo: repo,
            child: const RegisterScreen(
              authenticatedDestinationOverride: Scaffold(
                body: Center(child: Text('REG_OK')),
              ),
            ),
          ),
        );
        await tester.pump();

        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), 'Fanes');
        await tester.enterText(fields.at(1), 'new@cuantrack.id');
        await tester.enterText(fields.at(2), 'alpha123');
        await tester.enterText(fields.at(3), 'beta456');

        await tester.ensureVisible(find.text('Daftar'));
        await tester.tap(find.text('Daftar'));
        await tester.pump();

        expect(repo.registerCalled, isFalse);
        expect(find.text('Password tidak cocok'), findsOneWidget);

        // Fix confirmation password and submit
        await tester.enterText(fields.at(3), 'alpha123');
        await tester.ensureVisible(find.text('Daftar'));
        await tester.tap(find.text('Daftar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(repo.registerCalled, isTrue);
        expect(find.text('REG_OK'), findsOneWidget);
      },
    );
  });

  group('PIN & Biometric Offline Security Flow Tests', () {
    testWidgets(
      'PinLockScreen forwards 4-digit PIN, backspace, biometric, and forgot callbacks',
      (tester) async {
        String? capturedPin;
        bool biometricTapped = false;
        bool forgotTapped = false;

        await tester.pumpWidget(
          _wrapApp(
            child: PinLockScreen(
              showBiometric: true,
              onPinCompleted: (pin) => capturedPin = pin,
              onBiometricPressed: () => biometricTapped = true,
              onForgotPin: () => forgotTapped = true,
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Masukkan PIN Keamanan'), findsOneWidget);
        expect(find.text('Terenkripsi AES-256'), findsOneWidget);

        await tester.ensureVisible(find.byIcon(Icons.fingerprint_rounded));
        await tester.tap(find.byIcon(Icons.fingerprint_rounded));
        await tester.pump();
        expect(biometricTapped, isTrue);

        await tester.ensureVisible(find.text('Lupa PIN?'));
        await tester.tap(find.text('Lupa PIN?'));
        await tester.pump();
        expect(forgotTapped, isTrue);

        // Enter 1, 2, delete -> enter 3, 4, 5 -> completes with 4 digits
        for (final digit in ['1', '2']) {
          await tester.ensureVisible(find.text(digit));
          await tester.tap(find.text(digit));
          await tester.pump();
        }
        await tester.ensureVisible(find.byIcon(Icons.backspace_outlined));
        await tester.tap(find.byIcon(Icons.backspace_outlined));
        await tester.pump();
        expect(capturedPin, isNull);

        for (final digit in ['3', '4', '5']) {
          await tester.ensureVisible(find.text(digit));
          await tester.tap(find.text(digit));
          await tester.pump();
        }
        expect(capturedPin, isNotNull);
        expect(capturedPin!.length, 4);
      },
    );

    testWidgets(
      'ChangePinScreen rejects mismatched PIN and persists hardened PIN without plaintext in SharedPreferences',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final secureStore = _TestSecureStore();
        final pinService = PinSecurityService(
          secureStore: secureStore,
          iterations: 1500,
        );
        bool? popResult;

        await tester.pumpWidget(
          _wrapApp(
            child: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      popResult = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChangePinScreen(
                            userIdOverride: 'u_pin_test',
                            pinSecurityServiceOverride: pinService,
                          ),
                        ),
                      );
                    },
                    child: const Text('OPEN_CHANGE_PIN'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.text('OPEN_CHANGE_PIN'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Setel PIN Baru'), findsOneWidget);

        // First PIN: 4 taps of '1', confirm mismatch: 4 taps of '2'
        for (int i = 0; i < 4; i++) {
          await tester.ensureVisible(find.text('1'));
          await tester.tap(find.text('1'));
          await tester.pump();
        }
        expect(find.text('Konfirmasi PIN Baru'), findsOneWidget);

        for (int i = 0; i < 4; i++) {
          await tester.ensureVisible(find.text('2'));
          await tester.tap(find.text('2'));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Setel PIN Baru'), findsOneWidget);
        expect(await pinService.hasConfiguredPin('u_pin_test'), isFalse);

        // Enter matching PIN twice (4 taps of '4', then 4 taps of '4')
        for (int i = 0; i < 8; i++) {
          await tester.ensureVisible(find.text('4'));
          await tester.tap(find.text('4'));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 300));

        final prefs = await SharedPreferences.getInstance();
        expect(await pinService.isPinEnabled('u_pin_test'), isTrue);
        expect(await pinService.hasConfiguredPin('u_pin_test'), isTrue);
        expect(prefs.getString('userPin'), isNull);
        expect(popResult, isTrue);
      },
    );

    testWidgets(
      'BiometricActivationScreen handles unavailable device and persists account-scoped biometricEnabled on success',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final pinService = PinSecurityService(
          secureStore: _TestSecureStore(),
          iterations: 1500,
        );

        // Case 1: unavailable
        await tester.pumpWidget(
          _wrapApp(
            child: BiometricActivationScreen(
              userIdOverride: 'u_bio_test',
              pinSecurityServiceOverride: pinService,
              isAvailableOverride: () async => false,
            ),
          ),
        );
        await tester.pump();

        await tester.ensureVisible(find.text('Mulai Pemindaian'));
        await tester.tap(find.text('Mulai Pemindaian'));
        await tester.pump();

        expect(
          find.text('Biometrik tidak tersedia di perangkat ini'),
          findsOneWidget,
        );
        expect(await pinService.isBiometricEnabled('u_bio_test'), isFalse);

        // Case 2: available & authenticated -> saves biometricEnabled = true & pops true
        bool? popResult;
        await tester.pumpWidget(
          _wrapApp(
            child: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      popResult = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BiometricActivationScreen(
                            userIdOverride: 'u_bio_test',
                            pinSecurityServiceOverride: pinService,
                            isAvailableOverride: () async => true,
                            authenticateOverride: ({required reason}) async =>
                                true,
                          ),
                        ),
                      );
                    },
                    child: const Text('OPEN_BIO'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.text('OPEN_BIO'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.ensureVisible(find.text('Mulai Pemindaian'));
        await tester.tap(find.text('Mulai Pemindaian'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(await pinService.isBiometricEnabled('u_bio_test'), isTrue);
        expect(popResult, isTrue);
      },
    );
  });
}
