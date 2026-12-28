import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/services/pin_security_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/utils/local_auth_helper.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/fintech_components.dart';

class BiometricActivationScreen extends StatefulWidget {
  final Future<bool> Function()? isAvailableOverride;
  final Future<bool> Function({required String reason})? authenticateOverride;
  final String? userIdOverride;
  final PinSecurityService? pinSecurityServiceOverride;

  const BiometricActivationScreen({
    super.key,
    this.isAvailableOverride,
    this.authenticateOverride,
    this.userIdOverride,
    this.pinSecurityServiceOverride,
  });

  @override
  State<BiometricActivationScreen> createState() =>
      _BiometricActivationScreenState();
}

class _BiometricActivationScreenState extends State<BiometricActivationScreen> {
  bool _isAuthenticating = false;

  Future<void> _authenticate(BuildContext context) async {
    if (_isAuthenticating) return;
    setState(() => _isAuthenticating = true);

    try {
      final bool available = widget.isAvailableOverride != null
          ? await widget.isAvailableOverride!()
          : await LocalAuthHelper.isBiometricAvailable();
      if (!available) {
        if (context.mounted) {
          AppHelpers.showSnackBar(
            context,
            'Biometrik tidak tersedia di perangkat ini',
            isError: true,
          );
        }
        return;
      }

      const reason = 'Scan sidik jari Anda untuk mengaktifkan fitur ini';
      final bool success = widget.authenticateOverride != null
          ? await widget.authenticateOverride!(reason: reason)
          : await LocalAuthHelper.authenticate(reason: reason);

      if (success) {
        final uid =
            widget.userIdOverride ?? FirebaseAuth.instance.currentUser?.uid;
        if (uid == null || uid.isEmpty) {
          if (context.mounted) {
            AppHelpers.showSnackBar(
              context,
              'Sesi akun tidak ditemukan. Silakan masuk ulang.',
              isError: true,
            );
          }
          return;
        }
        final pinSecurity =
            widget.pinSecurityServiceOverride ?? PinSecurityService.instance;
        await pinSecurity.setBiometricEnabled(uid, true);

        if (context.mounted) {
          Navigator.pop(context, true);
        }
      } else {
        if (context.mounted) {
          AppHelpers.showSnackBar(
            context,
            'Autentikasi gagal, silakan coba lagi',
            isError: true,
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isAuthenticating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            Positioned(
              top: -80,
              left: 0,
              right: 0,
              height: 360,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppColors.ambientEmeraldGlow,
                ),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(AppDimens.lg),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - AppDimens.xl * 1.5)
                            .clamp(0.0, double.infinity),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Align(
                            alignment: Alignment.topRight,
                            child: InkWell(
                              onTap: () => Navigator.pop(context),
                              customBorder: const CircleBorder(),
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceElevated,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.hairline),
                                ),
                                child: Icon(
                                  Icons.close_rounded,
                                  color: AppColors.textPrimary,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                          Column(
                            children: [
                              const SizedBox(height: AppDimens.md),
                              Center(
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Container(
                                      width: 220,
                                      height: 220,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.hairline,
                                          width: 1,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      width: 180,
                                      height: 180,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.emeraldBorder,
                                          width: 1,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      width: 144,
                                      height: 144,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: RadialGradient(
                                          colors: [
                                            AppColors.primary.withValues(
                                              alpha: 0.24,
                                            ),
                                            Colors.transparent,
                                          ],
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.all(
                                        AppDimens.lg,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceCard,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.emeraldBorder,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.fingerprint_rounded,
                                        color: AppColors.primary,
                                        size: 56,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppDimens.lg),
                              Text(
                                'Aktifkan Biometrik',
                                style: AppStyles.heading1.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: AppDimens.s12),
                              Text(
                                'Gunakan sidik jari atau pemindaian wajah Anda untuk akses yang lebih cepat dan aman.',
                                style: AppStyles.bodyTextSecondary.copyWith(
                                  height: 1.5,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                          Column(
                            children: [
                              const SizedBox(height: AppDimens.lg),
                              _isAuthenticating
                                  ? Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: AppDimens.s12,
                                      ),
                                      child: CircularProgressIndicator(
                                        color: AppColors.primary,
                                      ),
                                    )
                                  : CustomButton(
                                      text: 'Mulai Pemindaian',
                                      usePill: true,
                                      gradient: AppColors.primaryButtonGradient,
                                      height: AppDimens.buttonHeightL,
                                      onPressed: () => _authenticate(context),
                                    ),
                              const SizedBox(height: AppDimens.s12),
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: Text(
                                  'Nanti Saja',
                                  style: AppStyles.bodyMedium.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppDimens.md),
                              FintechStatusBadge(
                                label: 'DATA TERENKRIPSI & AMAN',
                                color: AppColors.primary,
                                icon: Icons.verified_user_outlined,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
