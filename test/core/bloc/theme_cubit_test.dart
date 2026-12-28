import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuan_track/core/bloc/theme_cubit.dart';
import 'package:cuan_track/core/theme/app_colors.dart';
import 'package:cuan_track/core/widgets/app_canvas_background.dart';
import 'package:cuan_track/features/auth/domain/entities/user_entity.dart';
import 'package:cuan_track/features/auth/domain/repositories/auth_repository.dart';
import 'package:cuan_track/features/auth/domain/usecases/get_current_user_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/login_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/login_with_google_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/logout_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/register_usecase.dart';
import 'package:cuan_track/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:cuan_track/features/profile/presentation/pages/profile_screen.dart';

class _StubAuthRepository implements AuthRepository {
  @override
  Future<UserEntity?> getCurrentUser() async =>
      const UserEntity(uid: 'u_theme', email: 'theme@cuan.id', name: 'Xixi');

  @override
  Future<void> logout() async {}

  @override
  Future<void> linkGoogleAccount() async {}

  @override
  Future<void> deleteAccount() async {}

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppColors.setThemeMode(AppThemeMode.rosePinkLight);
  });

  group('ThemeCubit & AppColors dual-theme tokens', () {
    test('defaults to Rose Pink Light mode with light blush palette', () {
      final cubit = ThemeCubit();
      addTearDown(cubit.close);

      expect(cubit.state, AppThemeMode.rosePinkLight);
      expect(AppColors.isLight, isTrue);
      expect(AppColors.background, const Color(0xFFFDF6F9));
      expect(AppColors.primary, const Color(0xFFE11D62));
      expect(AppColors.heroTextPrimary, const Color(0xFF141218));
      expect(AppColors.textDisabled, const Color(0xFFB4B1BF));
    });

    test(
      'setTheme switches AppColors to Dark Emerald and persists to SharedPreferences',
      () async {
        final cubit = ThemeCubit();
        addTearDown(cubit.close);

        await cubit.setTheme(AppThemeMode.darkEmerald);

        expect(cubit.state, AppThemeMode.darkEmerald);
        expect(AppColors.isDark, isTrue);
        expect(AppColors.background, const Color(0xFF121315));
        expect(AppColors.primary, const Color(0xFF10B981));
        expect(AppColors.heroTextPrimary, const Color(0xFFFFFFFF));
        expect(AppColors.textDisabled, const Color(0xFF4D4D56));

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('app_theme_mode'), 'darkEmerald');
      },
    );

    test('loadSavedThemeMode restores persisted theme preference', () async {
      SharedPreferences.setMockInitialValues({'app_theme_mode': 'darkEmerald'});

      final restoredDark = await ThemeCubit.loadSavedThemeMode();
      expect(restoredDark, AppThemeMode.darkEmerald);
      expect(AppColors.isDark, isTrue);

      SharedPreferences.setMockInitialValues({
        'app_theme_mode': 'rosePinkLight',
      });
      final restoredLight = await ThemeCubit.loadSavedThemeMode();
      expect(restoredLight, AppThemeMode.rosePinkLight);
      expect(AppColors.isLight, isTrue);
    });

    test('toggleTheme alternates cleanly between both modes', () async {
      final cubit = ThemeCubit(initialMode: AppThemeMode.rosePinkLight);
      addTearDown(cubit.close);

      await cubit.toggleTheme();
      expect(cubit.state, AppThemeMode.darkEmerald);
      expect(AppColors.isDark, isTrue);

      await cubit.toggleTheme();
      expect(cubit.state, AppThemeMode.rosePinkLight);
      expect(AppColors.isLight, isTrue);
    });
  });

  group('ProfileScreen live theme switcher', () {
    testWidgets(
      'tapping Dark Emerald and Rose Pink tiles switches theme live',
      (tester) async {
        final themeCubit = ThemeCubit(initialMode: AppThemeMode.rosePinkLight);
        final authRepo = _StubAuthRepository();
        addTearDown(themeCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ThemeCubit>.value(value: themeCubit),
              BlocProvider<AuthBloc>(
                create: (_) => AuthBloc(
                  getCurrentUserUseCase: GetCurrentUserUseCase(authRepo),
                  loginUseCase: LoginUseCase(authRepo),
                  registerUseCase: RegisterUseCase(authRepo),
                  logoutUseCase: LogoutUseCase(authRepo),
                  loginWithGoogleUseCase: LoginWithGoogleUseCase(authRepo),
                  authRepository: authRepo,
                ),
              ),
            ],
            child: ScreenUtilInit(
              designSize: const Size(412, 917),
              builder: (context, _) {
                return BlocBuilder<ThemeCubit, AppThemeMode>(
                  builder: (context, mode) {
                    return MaterialApp(
                      theme: mode == AppThemeMode.rosePinkLight
                          ? ThemeData.light()
                          : ThemeData.dark(),
                      home: const ProfileScreen(
                        userUidOverride: 'u_theme',
                        userNameOverride: 'Xixi',
                        userEmailOverride: 'xixi@cuan.id',
                        isPremiumOverride: false,
                        appVersionOverride: '1.0.10',
                        supportUrlOverride: 'https://cuan.id/help',
                      ),
                    );
                  },
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final themeMenuRow = find.byKey(const Key('profile_theme_menu_row'));
        await tester.scrollUntilVisible(themeMenuRow, 250);
        await tester.pumpAndSettle();

        expect(themeMenuRow, findsOneWidget);
        await tester.tap(themeMenuRow);
        await tester.pumpAndSettle();

        final darkTile = find.byKey(const Key('theme_option_dark_emerald'));
        final roseTile = find.byKey(const Key('theme_option_rose_pink_light'));

        expect(darkTile, findsOneWidget);
        expect(roseTile, findsOneWidget);
        expect(themeCubit.state, AppThemeMode.rosePinkLight);

        await tester.tap(darkTile);
        await tester.pumpAndSettle();

        expect(themeCubit.state, AppThemeMode.darkEmerald);
        expect(AppColors.isDark, isTrue);

        await tester.tap(roseTile);
        await tester.pumpAndSettle();

        expect(themeCubit.state, AppThemeMode.rosePinkLight);
        expect(AppColors.isLight, isTrue);
      },
    );

    testWidgets(
      'ProfileScreen renders full Rose Pink and Dark Emerald labels at 1.15x font scale on 360dp width',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final themeCubit = ThemeCubit(initialMode: AppThemeMode.rosePinkLight);
        final authRepo = _StubAuthRepository();
        addTearDown(themeCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ThemeCubit>.value(value: themeCubit),
              BlocProvider<AuthBloc>(
                create: (_) => AuthBloc(
                  getCurrentUserUseCase: GetCurrentUserUseCase(authRepo),
                  loginUseCase: LoginUseCase(authRepo),
                  registerUseCase: RegisterUseCase(authRepo),
                  logoutUseCase: LogoutUseCase(authRepo),
                  loginWithGoogleUseCase: LoginWithGoogleUseCase(authRepo),
                  authRepository: authRepo,
                ),
              ),
            ],
            child: ScreenUtilInit(
              designSize: const Size(412, 917),
              builder: (context, _) {
                return MediaQuery(
                  data: const MediaQueryData(
                    size: Size(360, 780),
                    textScaler: TextScaler.linear(1.15),
                  ),
                  child: const MaterialApp(
                    home: ProfileScreen(
                      userUidOverride: 'u_theme',
                      userNameOverride: 'Xixi',
                      userEmailOverride: 'xixi@cuan.id',
                      isPremiumOverride: false,
                      appVersionOverride: '1.0.10',
                      supportUrlOverride: 'https://cuan.id/help',
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppCanvasBackground), findsOneWidget);
        final themeMenuRow = find.byKey(const Key('profile_theme_menu_row'));
        await tester.scrollUntilVisible(themeMenuRow, 250);
        await tester.pumpAndSettle();

        await tester.tap(themeMenuRow);
        await tester.pumpAndSettle();

        final roseTile = find.byKey(const Key('theme_option_rose_pink_light'));
        final darkTile = find.byKey(const Key('theme_option_dark_emerald'));
        final roseText = tester.widget<Text>(
          find.descendant(of: roseTile, matching: find.text('Rose Pink')),
        );
        final darkText = tester.widget<Text>(
          find.descendant(of: darkTile, matching: find.text('Dark Emerald')),
        );

        expect(roseText.overflow, isNull);
        expect(darkText.overflow, isNull);
        expect(roseText.softWrap, isTrue);
        expect(darkText.softWrap, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
