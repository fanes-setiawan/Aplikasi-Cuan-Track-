import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuan_track/features/auth/domain/entities/user_entity.dart';
import 'package:cuan_track/features/auth/domain/repositories/auth_repository.dart';
import 'package:cuan_track/features/auth/domain/usecases/get_current_user_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/login_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/login_with_google_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/logout_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/register_usecase.dart';
import 'package:cuan_track/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:cuan_track/features/profile/presentation/pages/account_info_screen.dart';
import 'package:cuan_track/features/profile/presentation/pages/notification_settings_screen.dart';
import 'package:cuan_track/features/profile/presentation/pages/profile_screen.dart';
import 'package:cuan_track/features/profile/presentation/pages/security_settings_screen.dart';

class _FakeAuthRepository implements AuthRepository {
  bool logoutCalled = false;
  bool linkGoogleCalled = false;
  bool deleteAccountCalled = false;

  @override
  Future<UserEntity?> getCurrentUser() async =>
      const UserEntity(uid: 'u_test', email: 'fanes@cuan.id', name: 'Fanes');

  @override
  Future<void> logout() async {
    logoutCalled = true;
  }

  @override
  Future<void> linkGoogleAccount() async {
    linkGoogleCalled = true;
  }

  @override
  Future<void> deleteAccount() async {
    deleteAccountCalled = true;
  }

  @override
  Future<UserEntity> loginWithEmailPassword(String email, String password) =>
      throw UnimplementedError();

  @override
  Future<UserEntity> loginWithGoogle() => throw UnimplementedError();

  @override
  Future<UserEntity> registerWithEmailPassword(String email, String password) =>
      throw UnimplementedError();

  @override
  Future<void> sendPasswordResetEmail(String email) =>
      throw UnimplementedError();
}

Widget _wrapWithApp({required Widget child, AuthRepository? authRepository}) {
  return ScreenUtilInit(
    designSize: const Size(412, 917),
    builder: (context, _) {
      final app = MaterialApp(
        key: UniqueKey(),
        theme: ThemeData.dark(),
        home: child,
      );
      if (authRepository != null) {
        return BlocProvider(
          key: UniqueKey(),
          create: (_) => AuthBloc(
            getCurrentUserUseCase: GetCurrentUserUseCase(authRepository),
            loginUseCase: LoginUseCase(authRepository),
            registerUseCase: RegisterUseCase(authRepository),
            logoutUseCase: LogoutUseCase(authRepository),
            loginWithGoogleUseCase: LoginWithGoogleUseCase(authRepository),
            authRepository: authRepository,
          ),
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

  group('ProfileScreen & AccountInfoScreen Isolated Tests', () {
    testWidgets(
      'displays user profile details, version, and navigates to Edit Profile preserving old save flow',
      (tester) async {
        final fakeAuth = _FakeAuthRepository();

        await tester.pumpWidget(
          _wrapWithApp(
            authRepository: fakeAuth,
            child: const ProfileScreen(
              userNameOverride: 'Fanes Pratama',
              userEmailOverride: 'fanes@cuantrack.id',
              userUidOverride: 'u_test_1',
              isPremiumOverride: true,
              appVersionOverride: '1.0.10',
              supportUrlOverride: 'https://cuantrack.id/help',
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Profil'), findsOneWidget);
        expect(find.text('FP'), findsOneWidget);
        expect(find.text('Fanes Pratama'), findsOneWidget);
        expect(find.text('fanes@cuantrack.id'), findsOneWidget);
        expect(find.text('Premium'), findsOneWidget);
        // Streamlined ProfileScreen removes duplicate/technical clutter
        expect(find.text('Informasi Akun'), findsNothing);
        expect(find.text('Enkripsi AES-256 aktif'), findsNothing);
        expect(find.text('Hapus Akun'), findsNothing);
        expect(find.text('Tautkan Akun Google'), findsNothing);

        // Tapping Premium badge opens consistent Premium status sheet
        await tester.tap(find.byKey(const Key('profile_premium_badge')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Cuan Premium Aktif'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.ensureVisible(find.text('VERSI 1.0.10'));
        expect(find.text('VERSI 1.0.10'), findsOneWidget);

        // Navigate to AccountInfoScreen via tapping Profile header card
        await tester.ensureVisible(
          find.byKey(const Key('profile_header_edit_button')),
        );
        await tester.tap(find.byKey(const Key('profile_header_edit_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(AccountInfoScreen), findsOneWidget);
        expect(find.text('Detail Informasi Akun'), findsOneWidget);
        expect(find.text('Enkripsi AES-256 aktif'), findsOneWidget);
        expect(find.text('Fanes Pratama'), findsWidgets);

        // Tap Simpan Perubahan -> pops back & shows existing snackbar
        await tester.ensureVisible(find.text('Simpan Perubahan'));
        await tester.tap(find.text('Simpan Perubahan'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(AccountInfoScreen), findsNothing);
        expect(find.text('Profil berhasil diperbarui'), findsOneWidget);
      },
    );

    testWidgets(
      'AccountInfoScreen validates name, keeps email read-only, updates live preview, and calls save handler',
      (tester) async {
        String? savedName;
        String? savedUsername;
        String? savedPhone;
        int saveCalls = 0;

        await tester.pumpWidget(
          _wrapWithApp(
            child: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => AccountInfoScreen(
                            initialName: 'Fanes Pratama',
                            initialEmail: 'fanes@cuantrack.id',
                            initialPhone: '081234567890',
                            onSaveOverride:
                                ({
                                  required String name,
                                  required String username,
                                  required String phone,
                                }) async {
                                  saveCalls++;
                                  savedName = name;
                                  savedUsername = username;
                                  savedPhone = phone;
                                },
                          ),
                        ),
                      );
                    },
                    child: const Text('Buka Edit'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Buka Edit'));
        await tester.pumpAndSettle();

        expect(find.text('FP'), findsOneWidget);
        expect(
          find.text('Email terhubung dengan akun masuk Anda'),
          findsOneWidget,
        );

        // Email TextField (index 2) must be readOnly
        final textFields = find.byType(TextField);
        expect(textFields, findsNWidgets(4));
        final emailField = tester.widget<TextField>(textFields.at(2));
        expect(emailField.readOnly, isTrue);

        // Enter too-short name -> blocked with error snackbar
        await tester.enterText(textFields.at(0), 'A');
        await tester.pump();
        await tester.ensureVisible(find.text('Simpan Perubahan'));
        await tester.tap(find.text('Simpan Perubahan'));
        await tester.pump();

        expect(saveCalls, 0);
        expect(find.text('Nama lengkap minimal 2 karakter'), findsOneWidget);
        expect(find.byType(AccountInfoScreen), findsOneWidget);

        // Enter valid name, username, phone -> live initials update & save succeeds
        await tester.enterText(textFields.at(0), '  Budi Santoso  ');
        await tester.enterText(textFields.at(1), '  budisan  ');
        await tester.enterText(textFields.at(3), '  +628111222333  ');
        await tester.pump();

        expect(find.text('BS'), findsOneWidget);
        expect(find.text('Budi Santoso'), findsOneWidget);

        await tester.ensureVisible(find.text('Simpan Perubahan'));
        await tester.tap(find.text('Simpan Perubahan'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(saveCalls, 1);
        expect(savedName, 'Budi Santoso');
        expect(savedUsername, 'budisan');
        expect(savedPhone, '+628111222333');
        expect(find.byType(AccountInfoScreen), findsNothing);
        expect(find.text('Profil berhasil diperbarui'), findsOneWidget);
      },
    );

    testWidgets(
      'ProfileScreen and AccountInfoScreen render without overflow at 360dp @ 1.15x font scale',
      (tester) async {
        final fakeAuth = _FakeAuthRepository();
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 800),
              textScaler: TextScaler.linear(1.15),
            ),
            child: _wrapWithApp(
              authRepository: fakeAuth,
              child: const ProfileScreen(
                userNameOverride: 'Fanes Pratama Setiawan',
                userEmailOverride: 'fanes.setiawan@cuantrack.id',
                userUidOverride: 'u_test_1',
                isPremiumOverride: true,
                appVersionOverride: '1.0.10',
                supportUrlOverride: 'https://cuantrack.id/help',
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(
          find.byKey(const Key('profile_header_edit_button')),
        );
        await tester.tap(find.byKey(const Key('profile_header_edit_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(AccountInfoScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'verifies logout dialog cancel & confirm, link Google, and delete account cancel safety',
      (tester) async {
        final fakeAuth = _FakeAuthRepository();

        await tester.pumpWidget(
          _wrapWithApp(
            authRepository: fakeAuth,
            child: const ProfileScreen(
              userNameOverride: 'Fanes',
              userEmailOverride: 'fanes@cuantrack.id',
              userUidOverride: 'u_test_1',
              isPremiumOverride: false,
              appVersionOverride: '1.0.10',
              supportUrlOverride: 'https://cuantrack.id/help',
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // Open AccountInfoScreen where rare account actions live
        await tester.tap(find.byKey(const Key('profile_header_edit_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(AccountInfoScreen), findsOneWidget);

        // Link Google Account triggers AuthBloc LinkGoogleAccountEvent
        await tester.ensureVisible(find.text('Tautkan Akun Google'));
        await tester.tap(find.text('Tautkan Akun Google'));
        await tester.pump();
        expect(fakeAuth.linkGoogleCalled, isTrue);

        // Delete Account -> Batal must NOT trigger deleteAccount
        await tester.ensureVisible(find.text('Hapus Akun'));
        await tester.tap(find.text('Hapus Akun'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          find.text('Tindakan ini tidak dapat dibatalkan!'),
          findsOneWidget,
        );
        await tester.tap(find.text('Batal'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(fakeAuth.deleteAccountCalled, isFalse);

        // Navigate back to ProfileScreen for Logout tests
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(ProfileScreen), findsOneWidget);

        // Logout -> Batal must NOT logout
        await tester.ensureVisible(find.text('Keluar'));
        await tester.tap(find.text('Keluar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Keluar Akun'), findsOneWidget);
        await tester.tap(find.text('Batal'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(fakeAuth.logoutCalled, isFalse);

        // Logout -> Confirm calls AuthRepository.logout()
        await tester.ensureVisible(find.text('Keluar'));
        await tester.tap(find.text('Keluar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.widgetWithText(ElevatedButton, 'Keluar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(fakeAuth.logoutCalled, isTrue);
      },
    );
  });

  group('NotificationSettingsScreen & SecuritySettingsScreen Tests', () {
    testWidgets(
      'NotificationSettingsScreen loads and persists exact SharedPreferences keys',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'dailyReminder': true,
          'monthlyReport': false,
          'promoOffer': false,
          'financialTips': true,
        });

        await tester.pumpWidget(
          _wrapWithApp(child: const NotificationSettingsScreen()),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Pengaturan Notifikasi'), findsOneWidget);
        expect(find.text('Pengingat Harian'), findsOneWidget);
        expect(find.text('Laporan Bulanan'), findsOneWidget);
        expect(find.text('Promo & Penawaran'), findsOneWidget);
        expect(find.text('Tips Keuangan'), findsOneWidget);

        final switches = find.byType(Switch);
        expect(switches, findsNWidgets(4));

        // Toggle Pengingat Harian (index 0: true -> false)
        await tester.tap(switches.at(0));
        await tester.pump();

        // Toggle Promo & Penawaran (index 2: false -> true)
        await tester.tap(switches.at(2));
        await tester.pump();

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('dailyReminder'), isFalse);
        expect(prefs.getBool('monthlyReport'), isFalse);
        expect(prefs.getBool('promoOffer'), isTrue);
        expect(prefs.getBool('financialTips'), isTrue);
      },
    );

    testWidgets(
      'SecuritySettingsScreen renders controls, persists autoLockDuration, and cancels encryption dialog safely',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'pinEnabled': false,
          'biometricEnabled': false,
          'autoLockDuration': 'Segera',
        });

        await tester.pumpWidget(
          _wrapWithApp(
            child: const SecuritySettingsScreen(userIdOverride: 'u_test_1'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Keamanan'), findsOneWidget);
        expect(find.text('Kunci PIN'), findsOneWidget);
        expect(find.text('Ubah PIN'), findsOneWidget);
        expect(find.text('Sidik Jari / Face ID'), findsOneWidget);
        expect(find.text('Otomatis Kunci'), findsOneWidget);
        expect(find.text('Segera'), findsOneWidget);

        // Change autoLockDuration dropdown to '1 Menit'
        await tester.tap(find.text('Segera'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.text('1 Menit'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('1 Menit'), findsOneWidget);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('sec_autolock_u_test_1'), '1 Menit');

        // Tap Enkripsi Data Cloud -> Batal must cancel safely without migrating
        await tester.ensureVisible(find.text('Enkripsi Data Cloud (Migrasi)'));
        await tester.tap(find.text('Enkripsi Data Cloud (Migrasi)'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Enkripsi Semua Data'), findsOneWidget);
        await tester.tap(find.text('Batal'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Enkripsi Semua Data'), findsNothing);
      },
    );

    testWidgets(
      'ProfileScreen navigates cleanly to NotificationSettingsScreen and SecuritySettingsScreen',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final fakeAuth = _FakeAuthRepository();

        await tester.pumpWidget(
          _wrapWithApp(
            authRepository: fakeAuth,
            child: const ProfileScreen(
              userNameOverride: 'Fanes',
              userEmailOverride: 'fanes@cuantrack.id',
              userUidOverride: 'u_test_1',
              isPremiumOverride: false,
              appVersionOverride: '1.0.10',
              supportUrlOverride: 'https://cuantrack.id/help',
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // Navigate to Notifikasi
        await tester.ensureVisible(find.text('Notifikasi'));
        await tester.tap(find.text('Notifikasi'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(NotificationSettingsScreen), findsOneWidget);

        // Back to Profile
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(ProfileScreen), findsOneWidget);

        // Navigate to Keamanan (Fingerprint/PIN)
        await tester.ensureVisible(find.text('Keamanan (Fingerprint/PIN)'));
        await tester.tap(find.text('Keamanan (Fingerprint/PIN)'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(SecuritySettingsScreen), findsOneWidget);
      },
    );
  });
}
