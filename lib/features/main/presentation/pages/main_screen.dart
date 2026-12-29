// ignore_for_file: library_private_types_in_public_api, deprecated_member_use

import 'dart:async';
import 'package:cuan_track/features/budget/presentation/pages/budget_screen.dart';
import 'package:cuan_track/features/history/presentation/pages/history_screen.dart';
import 'package:cuan_track/features/home/presentation/pages/home_screen.dart';
import 'package:cuan_track/features/analytics/presentation/pages/analytics_screen.dart';
import 'package:cuan_track/features/profile/presentation/pages/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import 'package:flutter/services.dart';
import '../../../../core/services/audio_service.dart';

import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/services/pin_security_service.dart';
import '../../../../core/utils/local_auth_helper.dart';
import '../../../auth/presentation/pages/change_pin_screen.dart';
import '../../../auth/presentation/pages/pin_lock_screen.dart';
import '../../../auth/presentation/pages/login_screen.dart';
import '../../../auth/presentation/widgets/pin_recovery_sheet.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/services/share_receipt_service.dart';
import '../../../smart_capture/domain/services/temp_file_cleaner.dart';
import '../../../transaction/presentation/widgets/receipt_analysis_sheet.dart';

class MainScreen extends StatefulWidget {
  static final GlobalKey<_MainScreenState> mainScreenKey =
      GlobalKey<_MainScreenState>();
  final PinSecurityService? pinSecurityServiceOverride;
  final String? userIdOverride;
  final Future<bool> Function({required String reason})?
  biometricAuthenticateOverride;
  final Future<bool> Function(BuildContext context)? forgotPinReauthOverride;
  final List<Widget>? pagesOverride;
  final bool? enableAiChatOverride;
  final bool skipShareInit;

  const MainScreen({
    super.key,
    this.pinSecurityServiceOverride,
    this.userIdOverride,
    this.biometricAuthenticateOverride,
    this.forgotPinReauthOverride,
    this.pagesOverride,
    this.enableAiChatOverride,
    this.skipShareInit = false,
  });

  static void switchTab(int index) {
    mainScreenKey.currentState?._updateIndex(index);
  }

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  bool _isAppLocked = false;
  bool _biometricEnabled = false;
  bool _isVerifyingPin = false;
  bool _isRecoveryInProgress = false;
  bool _isBiometricInProgress = false;
  int _pinResetToken = 0;
  String? _pinErrorMessage;
  Duration? _cooldownRemaining;
  Timer? _cooldownTimer;
  DateTime? _backgroundTime;
  StreamSubscription<SharedDocumentItem>? _shareSubscription;
  bool _isShowingSharedImport = false;

  PinSecurityService get _pinSecurity =>
      widget.pinSecurityServiceOverride ?? PinSecurityService.instance;

  String? get _activeUid =>
      widget.userIdOverride ?? FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkAppLock();
    if (!widget.skipShareInit) {
      _initShareReceiptListener();
    }
  }

  void _initShareReceiptListener() {
    _shareSubscription = ShareReceiptService.instance.onSharedDocument.listen((
      item,
    ) {
      _handleIncomingSharedDocument(item);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ShareReceiptService.instance.pullInitialNativeShares();
      if (mounted) {
        _drainSharedDocumentQueue();
      }
    });
  }

  void _handleIncomingSharedDocument(SharedDocumentItem item) {
    if (!mounted) return;
    if (_isAppLocked || _isShowingSharedImport) {
      ShareReceiptService.instance.deferDocument(item);
      return;
    }
    _presentSharedDocument(item);
  }

  void _drainSharedDocumentQueue() {
    if (!mounted || _isAppLocked || _isShowingSharedImport) return;
    final next = ShareReceiptService.instance.takeNextPendingDocument();
    if (next != null) {
      _presentSharedDocument(next);
    }
  }

  Future<void> _presentSharedDocument(SharedDocumentItem item) async {
    if (!mounted) return;
    _isShowingSharedImport = true;
    try {
      await ReceiptAnalysisSheet.show(context, item.path);
    } finally {
      await TempFileCleaner.deleteIfManaged(item.path);
      _isShowingSharedImport = false;
      if (mounted && !_isAppLocked) {
        _drainSharedDocumentQueue();
      }
    }
  }

  void _flushPendingSharedReceipt() {
    if (!_isAppLocked && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _drainSharedDocumentQueue();
        }
      });
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _shareSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _startCooldownTimer(Duration initialDuration) {
    _cooldownTimer?.cancel();
    if (initialDuration <= Duration.zero) {
      setState(() => _cooldownRemaining = null);
      return;
    }

    setState(() => _cooldownRemaining = initialDuration);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      final uid = _activeUid;
      if (!mounted || uid == null || uid.isEmpty) {
        timer.cancel();
        return;
      }
      final remaining = await _pinSecurity.getCooldownRemaining(uid);
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (remaining <= Duration.zero) {
        timer.cancel();
        final bioAllowed = await _pinSecurity.canUseBiometricUnlock(uid);
        if (!mounted) return;
        setState(() {
          _cooldownRemaining = null;
          _pinErrorMessage = null;
          _biometricEnabled = bioAllowed;
        });
      } else {
        setState(() => _cooldownRemaining = remaining);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // Do not stamp _backgroundTime while already locked, verifying biometric,
      // or in PIN recovery (prevents system auth dialogs from causing immediate
      // re-lock on resume).
      if (!_isAppLocked && !_isRecoveryInProgress && !_isBiometricInProgress) {
        _backgroundTime = DateTime.now();
      }
    } else if (state == AppLifecycleState.resumed) {
      _handleAppResume();
    }
  }

  Future<void> _handleAppResume() async {
    if (_isAppLocked || _isRecoveryInProgress || _isBiometricInProgress) {
      _backgroundTime = null;
      return;
    }

    final pausedAt = _backgroundTime;
    _backgroundTime = null;
    if (pausedAt == null) return;

    final uid = _activeUid;
    if (uid == null || uid.isEmpty) return;

    final shouldLock = await _pinSecurity.shouldLockApp(uid);
    if (!shouldLock) return;

    final durationStr = await _pinSecurity.getAutoLockDuration(uid);
    if (durationStr == 'Tidak Ada') return;

    final elapsed = DateTime.now().difference(pausedAt);
    final lockDuration = _parseDuration(durationStr);

    if (elapsed >= lockDuration) {
      await _lockAndSyncState(uid);
    }
  }

  Duration _parseDuration(String durationStr) {
    switch (durationStr) {
      case 'Segera':
        return Duration.zero;
      case '15 Detik':
        return const Duration(seconds: 15);
      case '1 Menit':
        return const Duration(minutes: 1);
      case '5 Menit':
        return const Duration(minutes: 5);
      case 'Tidak Ada':
        return const Duration(days: 365);
      default:
        return Duration.zero;
    }
  }

  Future<void> _checkAppLock() async {
    final uid = _activeUid;
    if (uid == null || uid.isEmpty) return;

    final shouldLock = await _pinSecurity.shouldLockApp(uid);
    if (shouldLock) {
      await _lockAndSyncState(uid);
    }
  }

  Future<void> _lockAndSyncState(String uid) async {
    final cooldown = await _pinSecurity.getCooldownRemaining(uid);
    final bioAllowed = await _pinSecurity.canUseBiometricUnlock(uid);
    final pinEnabled = await _pinSecurity.isPinEnabled(uid);
    final hasPin = await _pinSecurity.hasConfiguredPin(uid);

    if (!mounted) return;
    setState(() {
      _isAppLocked = true;
      _biometricEnabled = bioAllowed;
      _pinResetToken++;
      if (pinEnabled && !hasPin) {
        _pinErrorMessage =
            'Konfigurasi PIN tidak ditemukan. Gunakan "Lupa PIN?" untuk memulihkan akses.';
      }
    });
    if (cooldown > Duration.zero) {
      _startCooldownTimer(cooldown);
    }
  }

  Future<void> _authenticateBiometric() async {
    final uid = _activeUid;
    if (uid == null || uid.isEmpty) return;

    // Enforce policy: biometric cannot bypass active PIN cooldown or missing PIN state.
    final allowed = await _pinSecurity.canUseBiometricUnlock(uid);
    if (!allowed) {
      final cooldown = await _pinSecurity.getCooldownRemaining(uid);
      if (cooldown > Duration.zero) {
        _startCooldownTimer(cooldown);
      } else if (mounted) {
        setState(() {
          _pinErrorMessage =
              'Biometrik tidak tersedia. Gunakan PIN atau "Lupa PIN?" untuk verifikasi.';
        });
      }
      return;
    }

    const reason = 'Harap verifikasi identitas Anda untuk masuk';
    _isBiometricInProgress = true;
    final bool success;
    try {
      success = widget.biometricAuthenticateOverride != null
          ? await widget.biometricAuthenticateOverride!(reason: reason)
          : await LocalAuthHelper.authenticate(reason: reason);
    } finally {
      _isBiometricInProgress = false;
    }

    if (!mounted) return;
    if (success) {
      _cooldownTimer?.cancel();
      _backgroundTime = null;
      setState(() {
        _isAppLocked = false;
        _pinErrorMessage = null;
        _cooldownRemaining = null;
      });
      _flushPendingSharedReceipt();
    } else {
      setState(() {
        _pinErrorMessage = 'Verifikasi biometrik gagal. Silakan coba lagi.';
      });
    }
  }

  Future<void> _handlePinCompleted(String pin) async {
    final uid = _activeUid;
    if (uid == null || uid.isEmpty || _isVerifyingPin) return;

    setState(() => _isVerifyingPin = true);
    final result = await _pinSecurity.verifyPin(uid, pin);
    if (!mounted) return;

    switch (result.status) {
      case PinVerifyStatus.success:
        _cooldownTimer?.cancel();
        _backgroundTime = null;
        setState(() {
          _isVerifyingPin = false;
          _isAppLocked = false;
          _pinErrorMessage = null;
          _cooldownRemaining = null;
          _pinResetToken++;
        });
        _flushPendingSharedReceipt();
        break;

      case PinVerifyStatus.invalid:
        setState(() {
          _isVerifyingPin = false;
          _pinResetToken++;
          _pinErrorMessage =
              'PIN salah. Sisa percobaan: ${result.remainingAttempts}.';
        });
        break;

      case PinVerifyStatus.lockedOut:
        setState(() {
          _isVerifyingPin = false;
          _pinResetToken++;
          _pinErrorMessage = null;
          _biometricEnabled = false;
        });
        _startCooldownTimer(result.cooldownRemaining);
        break;

      case PinVerifyStatus.missingPin:
      case PinVerifyStatus.storageError:
        setState(() {
          _isVerifyingPin = false;
          _pinResetToken++;
          _biometricEnabled = false;
          _pinErrorMessage =
              'Konfigurasi PIN tidak ditemukan atau tidak konsisten. Gunakan "Lupa PIN?" untuk memulihkan akses.';
        });
        break;
    }
  }

  Future<void> _handleForgotPin() async {
    final uid = _activeUid;
    if (uid == null || uid.isEmpty) {
      AppHelpers.showSnackBar(
        context,
        'Sesi akun tidak ditemukan. Silakan masuk ulang.',
        isError: true,
      );
      return;
    }

    final navigator = Navigator.of(context);
    _isRecoveryInProgress = true;
    try {
      final Future<bool> reauthFuture = widget.forgotPinReauthOverride != null
          ? widget.forgotPinReauthOverride!(context)
          : PinRecoverySheet.show(context);
      final bool reauthenticated = await reauthFuture;

      if (!mounted || !reauthenticated) {
        return;
      }

      final bool? pinUpdated = await navigator.push<bool>(
        AppMotion.route<bool>(
          ChangePinScreen(
            userIdOverride: widget.userIdOverride ?? uid,
            pinSecurityServiceOverride: widget.pinSecurityServiceOverride,
          ),
        ),
      );

      if (!mounted) return;
      if (pinUpdated == true) {
        _cooldownTimer?.cancel();
        _backgroundTime = null;
        final bioAllowed = await _pinSecurity.canUseBiometricUnlock(uid);
        if (!mounted) return;
        setState(() {
          _isAppLocked = false;
          _pinErrorMessage = null;
          _cooldownRemaining = null;
          _biometricEnabled = bioAllowed;
          _pinResetToken++;
        });
        _flushPendingSharedReceipt();
      }
    } finally {
      _isRecoveryInProgress = false;
    }
  }

  late final List<Widget> _pages = [
    HomeScreen(enableAiChatOverride: widget.enableAiChatOverride),
    const HistoryScreen(),
    const AnalyticsScreen(),
    const BudgetScreen(),
    const ProfileScreen(),
  ];

  void _updateIndex(int index) {
    if (_currentIndex != index) {
      AudioService().playClick();
    }
    setState(() {
      _currentIndex = index;
    });
  }

  DateTime? _lastPressedAt;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is Unauthenticated) {
          Navigator.pushAndRemoveUntil(
            context,
            AppMotion.route(const LoginScreen()),
            (route) => false,
          );
        }
      },
      child: PopScope(
        canPop: false,
        onPopInvoked: (didPop) async {
          if (didPop) return;

          if (_isAppLocked) return;

          if (_currentIndex != 0) {
            setState(() {
              _currentIndex = 0;
            });
            return;
          }

          final now = DateTime.now();
          final backButtonHasNotBeenPressedOrSnackBarHasExpired =
              _lastPressedAt == null ||
              now.difference(_lastPressedAt!) > const Duration(seconds: 2);

          if (backButtonHasNotBeenPressedOrSnackBarHasExpired) {
            _lastPressedAt = now;
            AppHelpers.showSnackBar(context, 'Klik sekali lagi untuk keluar');
          } else {
            SystemNavigator.pop();
          }
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Stack(
            children: [
              AppAnimatedTabView(
                currentIndex: _currentIndex,
                children: widget.pagesOverride ?? _pages,
              ),
              if (_isAppLocked)
                Positioned.fill(
                  child: PinLockScreen(
                    showBiometric: _biometricEnabled,
                    resetToken: _pinResetToken,
                    errorMessage: _pinErrorMessage,
                    cooldownRemaining: _cooldownRemaining,
                    isBusy: _isVerifyingPin,
                    onPinCompleted: _handlePinCompleted,
                    onBiometricPressed: _authenticateBiometric,
                    onForgotPin: _handleForgotPin,
                  ),
                ),
            ],
          ),
          bottomNavigationBar: _isAppLocked
              ? null
              : Container(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceDeep,
                    border: Border(
                      top: BorderSide(color: AppColors.hairline, width: 1),
                    ),
                  ),
                  child: BottomNavigationBar(
                    currentIndex: _currentIndex,
                    onTap: _updateIndex,
                    type: BottomNavigationBarType.fixed,
                    backgroundColor: AppColors.surfaceDeep,
                    selectedItemColor: AppColors.primary,
                    unselectedItemColor: AppColors.textMuted,
                    selectedFontSize: 11,
                    unselectedFontSize: 11,
                    selectedLabelStyle: AppStyles.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                    unselectedLabelStyle: AppStyles.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                    ),
                    elevation: 0,
                    items: [
                      BottomNavigationBarItem(
                        icon: _buildIcon(AppAssets.iconHome, false),
                        activeIcon: _buildIcon(AppAssets.iconHome, true),
                        label: 'Beranda',
                      ),
                      BottomNavigationBarItem(
                        icon: _buildIcon(AppAssets.iconHistory, false),
                        activeIcon: _buildIcon(AppAssets.iconHistory, true),
                        label: 'Riwayat',
                      ),
                      BottomNavigationBarItem(
                        icon: _buildIcon(AppAssets.iconStats, false),
                        activeIcon: _buildIcon(AppAssets.iconStats, true),
                        label: 'Statistik',
                      ),
                      BottomNavigationBarItem(
                        icon: _buildIcon(AppAssets.iconBudget, false),
                        activeIcon: _buildIcon(AppAssets.iconBudget, true),
                        label: 'Anggaran',
                      ),
                      BottomNavigationBarItem(
                        icon: _buildIcon(AppAssets.iconProfile, false),
                        activeIcon: _buildIcon(AppAssets.iconProfile, true),
                        label: 'Profil',
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildIcon(String assetPath, bool isActive) {
    final isLight = AppColors.isLight;
    return AnimatedContainer(
      duration: AppDimens.durationFast,
      curve: AppDimens.motionCurve,
      margin: const EdgeInsets.only(bottom: 3),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      decoration: BoxDecoration(
        color: isActive
            ? (isLight ? AppColors.emeraldMuted : AppColors.emeraldTint)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppDimens.radiusPill),
      ),
      child: SvgPicture.asset(
        assetPath,
        width: 20,
        height: 20,
        colorFilter: ColorFilter.mode(
          isActive
              ? (isLight ? AppColors.primary : AppColors.emeraldBright)
              : AppColors.textMuted,
          BlendMode.srcIn,
        ),
      ),
    );
  }
}
