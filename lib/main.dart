import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cuan_track/core/theme/app_colors.dart';
import 'package:cuan_track/features/splash/presentation/pages/splash_screen.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth_event.dart';
import 'features/home/presentation/bloc/home_bloc.dart';
import 'features/transaction/presentation/bloc/add_transaction_bloc.dart';
import 'features/history/presentation/bloc/history_bloc.dart';
import 'features/budget/presentation/bloc/budget_bloc.dart';
import 'features/budget/presentation/bloc/add_budget_bloc.dart';
import 'features/payment_method/presentation/bloc/payment_method_bloc.dart';
import 'features/category/presentation/bloc/category_bloc.dart';
import 'features/transaction/presentation/bloc/action/transaction_action_bloc.dart';
import 'features/analytics/presentation/bloc/analytics_bloc.dart';
import 'features/savings/presentation/bloc/savings_bloc.dart';
import 'features/savings/presentation/bloc/savings_category_bloc.dart';
import 'features/debt/presentation/bloc/debt_bloc.dart';
import 'core/bloc/privacy_cubit.dart';
import 'core/bloc/theme_cubit.dart';
import 'injection_container.dart' as di;
import 'firebase_options.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'core/services/notification_service.dart';
import 'core/services/ai_tone_service.dart';
import 'core/services/audio_service.dart';
import 'core/services/ad_service.dart';
import 'core/services/share_receipt_service.dart';
import 'features/smart_capture/domain/services/temp_file_cleaner.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

Future<void> _activateFirebaseAppCheck() async {
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleDeviceCheckProvider(),
    );
  } catch (e) {
    if (kDebugMode) {
      debugPrint('Firebase App Check activation skipped: ${e.runtimeType}');
    }
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // In production (release mode), disable all print and debugPrint output
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await _activateFirebaseAppCheck();

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  await NotificationService().init();
  await AudioService().init();
  await dotenv.load(fileName: ".env");

  await initializeDateFormatting('id_ID', null);
  await di.init();
  await di.sl<AdService>().init();
  await AIToneService.instance.load();
  await ShareReceiptService.instance.bootstrap();
  TempFileCleaner.sweepStaleFiles();
  final initialThemeMode = await ThemeCubit.loadSavedThemeMode();
  runApp(MyApp(initialThemeMode: initialThemeMode));
}

class MyApp extends StatelessWidget {
  final AppThemeMode initialThemeMode;

  const MyApp({super.key, this.initialThemeMode = AppThemeMode.rosePinkLight});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(
          create: (_) => di.sl<AuthBloc>()..add(CheckAuthStatus()),
        ),
        BlocProvider<HomeBloc>(create: (_) => di.sl<HomeBloc>()),
        BlocProvider<AddTransactionBloc>(
          create: (_) => di.sl<AddTransactionBloc>(),
        ),
        BlocProvider<HistoryBloc>(create: (_) => di.sl<HistoryBloc>()),
        BlocProvider<BudgetBloc>(create: (_) => di.sl<BudgetBloc>()),
        BlocProvider<AddBudgetBloc>(create: (_) => di.sl<AddBudgetBloc>()),
        BlocProvider<PaymentMethodBloc>(
          create: (_) => di.sl<PaymentMethodBloc>(),
        ),
        BlocProvider<CategoryBloc>(create: (_) => di.sl<CategoryBloc>()),
        BlocProvider<TransactionActionBloc>(
          create: (_) => di.sl<TransactionActionBloc>(),
        ),
        BlocProvider<AnalyticsBloc>(create: (_) => di.sl<AnalyticsBloc>()),
        BlocProvider<SavingsBloc>(create: (_) => di.sl<SavingsBloc>()),
        BlocProvider<SavingsCategoryBloc>(
          create: (_) => di.sl<SavingsCategoryBloc>(),
        ),
        BlocProvider<DebtBloc>(create: (_) => di.sl<DebtBloc>()),
        BlocProvider<PrivacyCubit>(create: (_) => PrivacyCubit()),
        BlocProvider<ThemeCubit>(
          create: (_) => ThemeCubit(initialMode: initialThemeMode),
        ),
      ],
      child: ScreenUtilInit(
        designSize: const Size(412, 917),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (context, child) {
          return BlocBuilder<ThemeCubit, AppThemeMode>(
            builder: (context, themeMode) {
              final isLight = themeMode == AppThemeMode.rosePinkLight;
              final baseTextTheme = isLight
                  ? ThemeData.light().textTheme
                  : ThemeData.dark().textTheme;

              return MaterialApp(
                title: 'Cuan Track',
                debugShowCheckedModeBanner: false,
                theme: ThemeData(
                  brightness: isLight ? Brightness.light : Brightness.dark,
                  scaffoldBackgroundColor: AppColors.background,
                  colorScheme: isLight
                      ? ColorScheme.light(
                          primary: AppColors.primary,
                          onPrimary: AppColors.onPrimary,
                          secondary: AppColors.emeraldBright,
                          onSecondary: AppColors.onPrimary,
                          surface: AppColors.surfaceCard,
                          onSurface: AppColors.textPrimary,
                          error: AppColors.error,
                        )
                      : ColorScheme.dark(
                          primary: AppColors.primary,
                          onPrimary: AppColors.onPrimary,
                          secondary: AppColors.emeraldBright,
                          onSecondary: AppColors.onPrimary,
                          surface: AppColors.surfaceCard,
                          onSurface: AppColors.textPrimary,
                          error: AppColors.error,
                        ),
                  dividerColor: AppColors.hairline,
                  textTheme: GoogleFonts.interTextTheme(baseTextTheme).apply(
                    bodyColor: AppColors.textPrimary,
                    displayColor: AppColors.textPrimary,
                  ),
                  appBarTheme: AppBarTheme(
                    backgroundColor: AppColors.background,
                    foregroundColor: AppColors.textPrimary,
                    elevation: 0,
                    scrolledUnderElevation: 0,
                    systemOverlayStyle:
                        (isLight
                                ? SystemUiOverlayStyle.dark
                                : SystemUiOverlayStyle.light)
                            .copyWith(statusBarColor: Colors.transparent),
                  ),
                  cardTheme: CardThemeData(
                    color: AppColors.surfaceCard,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(color: AppColors.hairline, width: 1),
                    ),
                  ),
                  dialogTheme: DialogThemeData(
                    backgroundColor: AppColors.surfaceCard,
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: AppColors.hairline, width: 1),
                    ),
                  ),
                  bottomSheetTheme: BottomSheetThemeData(
                    backgroundColor: AppColors.surfaceCard,
                    surfaceTintColor: Colors.transparent,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                    ),
                  ),
                  inputDecorationTheme: InputDecorationTheme(
                    filled: true,
                    fillColor: AppColors.surfaceElevated,
                    hintStyle: TextStyle(color: AppColors.textMuted),
                    labelStyle: TextStyle(color: AppColors.textSecondary),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.hairline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.hairline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.primary,
                        width: 1.2,
                      ),
                    ),
                  ),
                  snackBarTheme: SnackBarThemeData(
                    backgroundColor: AppColors.surfaceElevated,
                    contentTextStyle: TextStyle(color: AppColors.textPrimary),
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: AppColors.hairline),
                    ),
                  ),
                  useMaterial3: true,
                ),
                home: const SplashScreen(),
              );
            },
          );
        },
      ),
    );
  }
}
