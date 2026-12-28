import 'package:cuan_track/core/presentation/pages/maintenance_screen.dart';
import 'package:cuan_track/core/services/remote_config_service.dart';
import 'package:cuan_track/features/main/presentation/pages/main_screen.dart';
import 'package:cuan_track/injection_container.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:new_version_plus/new_version_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/cuan_flow_logo.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../auth/presentation/pages/login_screen.dart';
import '../../../onboarding/presentation/pages/onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  final bool? maintenanceModeOverride;
  final bool skipVersionCheck;
  final Widget? authenticatedDestinationOverride;
  final Duration? animationDurationOverride;

  const SplashScreen({
    super.key,
    this.maintenanceModeOverride,
    this.skipVersionCheck = false,
    this.authenticatedDestinationOverride,
    this.animationDurationOverride,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _defaultConnectedMotionDuration = Duration(
    milliseconds: 2200,
  );

  late final AnimationController _controller;
  bool _animationCompleted = false;
  bool _navigationTriggered = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration:
          widget.animationDurationOverride ?? _defaultConnectedMotionDuration,
    );
    _controller.addStatusListener(_handleAnimationStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _controller.value = 1.0;
      _animationCompleted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _checkAndNavigate(context);
      });
    } else {
      _controller.forward();
    }
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _animationCompleted = true;
      if (mounted) {
        _checkAndNavigate(context);
      }
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleAnimationStatus);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleNavigation(
    BuildContext context,
    AuthState authState,
  ) async {
    final bool isMaintenance =
        widget.maintenanceModeOverride ??
        sl<RemoteConfigService>().maintenanceMode;

    if (isMaintenance) {
      if (context.mounted) {
        Navigator.pushReplacement(
          context,
          AppMotion.route(const MaintenanceScreen(isUpdateRequired: false)),
        );
      }
      return;
    }

    if (!widget.skipVersionCheck) {
      final newVersion = NewVersionPlus();
      try {
        final status = await newVersion.getVersionStatus();
        if (status != null && status.canUpdate) {
          if (context.mounted) {
            Navigator.pushReplacement(
              context,
              AppMotion.route(
                MaintenanceScreen(
                  isUpdateRequired: true,
                  storeUrl: status.appStoreLink,
                ),
              ),
            );
          }
          return;
        }
      } catch (_) {
        // Fallback: If new_version_plus fails, proceed normally.
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final bool hasSeenOnboarding = prefs.getBool('hasSeenOnboarding') ?? false;

    if (!context.mounted) return;

    Widget nextScreen;
    if (authState is Authenticated) {
      nextScreen =
          widget.authenticatedDestinationOverride ?? const MainScreen();
    } else if (authState is Unauthenticated || authState is AuthError) {
      nextScreen = hasSeenOnboarding
          ? const LoginScreen()
          : const OnboardingScreen();
    } else {
      return;
    }

    Navigator.pushReplacement(context, AppMotion.route(nextScreen));
  }

  void _checkAndNavigate(BuildContext context) {
    if (_navigationTriggered || !_animationCompleted) return;

    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated ||
        authState is Unauthenticated ||
        authState is AuthError) {
      _navigationTriggered = true;
      _handleNavigation(context, authState);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Always crisp white (#FFFFFF) with Emerald accents to seamlessly hand off
    // from Android 12+ and iOS native splash screens with zero flicker.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: CuanFlowColors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: BlocListener<AuthBloc, AuthState>(
        listener: (context, _) => _checkAndNavigate(context),
        child: Scaffold(
          backgroundColor: CuanFlowColors.white,
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppDimens.xl),
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final t = _controller.value;
                    // Phase 5 (1800–2200ms => 0.818..1.0): Wordmark fade-in + slide
                    final wordmarkRaw = ((t - 0.818) / (1.0 - 0.818)).clamp(
                      0.0,
                      1.0,
                    );
                    final wordmarkOpacity = Curves.easeOutCubic.transform(
                      wordmarkRaw,
                    );
                    final wordmarkSlideY = (1.0 - wordmarkOpacity) * 10.0;

                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CuanFlowLogo(
                          key: const Key('splash_cuan_flow_logo'),
                          size: 108,
                          progress: t,
                        ),
                        const SizedBox(height: AppDimens.lg),
                        Opacity(
                          opacity: wordmarkOpacity,
                          child: Transform.translate(
                            offset: Offset(0, wordmarkSlideY),
                            child: Column(
                              children: [
                                RichText(
                                  key: const Key('splash_wordmark'),
                                  text: TextSpan(
                                    style: AppStyles.heading1.copyWith(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 3.2,
                                    ),
                                    children: const [
                                      TextSpan(
                                        text: 'CUAN ',
                                        style: TextStyle(
                                          color: CuanFlowColors.darkInk,
                                        ),
                                      ),
                                      TextSpan(
                                        text: 'TRACK',
                                        style: TextStyle(
                                          color: CuanFlowColors.emerald,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppDimens.xs),
                                Text(
                                  'Connected Finance',
                                  style: AppStyles.caption.copyWith(
                                    color: const Color(0xFF64748B),
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
