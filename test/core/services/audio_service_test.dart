import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuan_track/core/services/audio_service.dart';
import 'package:cuan_track/features/auth/domain/entities/user_entity.dart';
import 'package:cuan_track/features/auth/domain/repositories/auth_repository.dart';
import 'package:cuan_track/features/auth/domain/usecases/get_current_user_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/login_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/login_with_google_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/logout_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/register_usecase.dart';
import 'package:cuan_track/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:cuan_track/features/auth/presentation/bloc/auth_event.dart';
import 'package:cuan_track/features/auth/presentation/bloc/auth_state.dart';
import 'package:cuan_track/features/auth/presentation/pages/login_screen.dart';
import 'package:cuan_track/features/splash/presentation/pages/splash_screen.dart';

class _SoundTestAuthRepo implements AuthRepository {
  final UserEntity? user;

  _SoundTestAuthRepo({this.user});

  @override
  Future<UserEntity?> getCurrentUser() async => user;

  @override
  Future<UserEntity> loginWithEmailPassword(String email, String password) =>
      throw UnimplementedError();
  @override
  Future<UserEntity> loginWithGoogle() => throw UnimplementedError();
  @override
  Future<void> logout() async {}
  @override
  Future<void> deleteAccount() async {}
  @override
  Future<void> linkGoogleAccount() async {}
  @override
  Future<UserEntity> registerWithEmailPassword(String email, String password) =>
      throw UnimplementedError();
  @override
  Future<void> sendPasswordResetEmail(String email) async {}
}

Widget _wrapSplash({required AuthRepository repo, required Widget splash}) {
  return ScreenUtilInit(
    key: UniqueKey(),
    designSize: const Size(412, 917),
    builder: (_, _) => BlocProvider(
      key: UniqueKey(),
      create: (_) => AuthBloc(
        getCurrentUserUseCase: GetCurrentUserUseCase(repo),
        loginUseCase: LoginUseCase(repo),
        registerUseCase: RegisterUseCase(repo),
        logoutUseCase: LogoutUseCase(repo),
        loginWithGoogleUseCase: LoginWithGoogleUseCase(repo),
        authRepository: repo,
      )..add(CheckAuthStatus()),
      child: MaterialApp(home: splash),
    ),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    AudioService().resetForTesting();
  });

  tearDown(() {
    AudioService().resetForTesting();
  });

  group('Cuan Track Sound Experience — Unit & Asset Tests', () {
    test(
      'original cohesive WAV assets exist and are valid non-empty PCM files',
      () {
        final splash = File('assets/sounds/splash_chime.wav');
        final income = File('assets/sounds/income_chime.wav');
        final expense = File('assets/sounds/expense_soft.wav');

        for (final file in [splash, income, expense]) {
          expect(file.existsSync(), isTrue, reason: '${file.path} must exist');
          final bytes = file.readAsBytesSync();
          expect(bytes.length, greaterThan(4096));
          // Verify RIFF WAV header
          expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
          expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
        }
      },
    );

    test(
      'income and expense play distinct assets with soft volumes and anti-overlap debounce',
      () async {
        final played = <(CuanSoundCue, String, double)>[];
        AudioService().playHandlerOverride = (cue, asset, volume) async {
          played.add((cue, asset, volume));
        };

        // Income plays income_chime.wav
        expect(await AudioService().playIncome(), isTrue);
        // Immediate duplicate income call is debounced (no overlap)
        expect(await AudioService().playIncome(), isFalse);

        // Expense plays distinct expense_soft.wav even immediately after income
        expect(await AudioService().playExpense(), isTrue);
        // Immediate duplicate expense call is debounced
        expect(await AudioService().playExpense(), isFalse);

        expect(played.length, 2);
        expect(played[0].$1, CuanSoundCue.income);
        expect(played[0].$2, 'sounds/income_chime.wav');
        expect(played[0].$3, lessThanOrEqualTo(0.7));

        expect(played[1].$1, CuanSoundCue.expense);
        expect(played[1].$2, 'sounds/expense_soft.wav');
        expect(played[1].$3, lessThanOrEqualTo(0.7));
        expect(played[0].$2, isNot(equals(played[1].$2)));
      },
    );

    test(
      'respects soundEnabled=false and safe dispose without throwing',
      () async {
        final played = <CuanSoundCue>[];
        AudioService().playHandlerOverride = (cue, _, _) async {
          played.add(cue);
        };

        AudioService().setSoundEnabled(false);
        expect(await AudioService().playIncome(), isFalse);
        expect(await AudioService().playExpense(), isFalse);
        expect(await AudioService().playSplashSuccess(), isFalse);
        expect(played, isEmpty);

        await AudioService().dispose();
      },
    );
  });

  group('Cuan Track Sound Experience — Splash Lifecycle Tests', () {
    testWidgets(
      'Splash success plays Ting-Tung chime strictly ONCE even across rebuilds and fast navigation',
      (tester) async {
        SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true});
        final played = <CuanSoundCue>[];
        AudioService().playHandlerOverride = (cue, _, _) async {
          played.add(cue);
        };

        final repo = _SoundTestAuthRepo(
          user: const UserEntity(uid: 'u1', email: 'a@b.id', name: 'Fanes'),
        );

        await tester.pumpWidget(
          _wrapSplash(
            repo: repo,
            splash: const SplashScreen(
              maintenanceModeOverride: false,
              skipVersionCheck: true,
              animationDurationOverride: Duration(milliseconds: 120),
              authenticatedDestinationOverride: Scaffold(
                body: Center(child: Text('HOME_READY')),
              ),
            ),
          ),
        );

        // Trigger extra rebuilds during splash animation
        await tester.pump(const Duration(milliseconds: 60));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('HOME_READY'), findsOneWidget);
        expect(played, [CuanSoundCue.splashSuccess]);

        // Even if playSplashSuccess is invoked again in the same session, it never replays
        expect(await AudioService().playSplashSuccess(), isFalse);
        expect(played.length, 1);
      },
    );

    testWidgets('Splash does NOT play chime on AuthError or maintenance mode', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true});
      final played = <CuanSoundCue>[];
      AudioService().playHandlerOverride = (cue, _, _) async {
        played.add(cue);
      };

      // 1. AuthError case (directly emit AuthError on AuthBloc)
      final errorRepo = _SoundTestAuthRepo(user: null);
      final errorBloc = AuthBloc(
        getCurrentUserUseCase: GetCurrentUserUseCase(errorRepo),
        loginUseCase: LoginUseCase(errorRepo),
        registerUseCase: RegisterUseCase(errorRepo),
        logoutUseCase: LogoutUseCase(errorRepo),
        loginWithGoogleUseCase: LoginWithGoogleUseCase(errorRepo),
        authRepository: errorRepo,
      );
      addTearDown(errorBloc.close);
      // ignore: invalid_use_of_visible_for_testing_member
      errorBloc.emit(AuthError('Startup auth failure'));

      await tester.pumpWidget(
        ScreenUtilInit(
          key: UniqueKey(),
          designSize: const Size(412, 917),
          builder: (_, _) => BlocProvider<AuthBloc>.value(
            key: UniqueKey(),
            value: errorBloc,
            child: const MaterialApp(
              home: SplashScreen(
                maintenanceModeOverride: false,
                skipVersionCheck: true,
                animationDurationOverride: Duration(milliseconds: 100),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(played, isEmpty);

      // 2. Maintenance mode case
      AudioService().resetForTesting();
      AudioService().playHandlerOverride = (cue, _, _) async {
        played.add(cue);
      };
      final okRepo = _SoundTestAuthRepo(user: null);
      await tester.pumpWidget(
        _wrapSplash(
          repo: okRepo,
          splash: const SplashScreen(
            maintenanceModeOverride: true,
            skipVersionCheck: true,
            animationDurationOverride: Duration(milliseconds: 100),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 500));

      expect(played, isEmpty);
    });
  });
}
