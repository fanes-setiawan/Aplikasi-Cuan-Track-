import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../injection_container.dart';
import '../../constants/app_dimens.dart';
import '../../services/remote_config_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_styles.dart';
import '../../widgets/app_canvas_background.dart';
import '../../widgets/custom_button.dart';

class MaintenanceScreen extends StatelessWidget {
  final bool isUpdateRequired;
  final String? storeUrl;

  const MaintenanceScreen({
    super.key,
    this.isUpdateRequired = false,
    this.storeUrl,
  });

  Future<void> _handleAction() async {
    final remoteConfig = sl<RemoteConfigService>();

    final defaultStoreUrl = Platform.isIOS
        ? 'https://apps.apple.com/app/idYOUR_APP_ID'
        : 'https://play.google.com/store/apps/details?id=com.fanes.cuan_track';

    final targetUrl = isUpdateRequired
        ? (storeUrl ?? defaultStoreUrl)
        : remoteConfig.supportContactUrl;

    if (targetUrl.isNotEmpty) {
      final uri = Uri.parse(targetUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimens.xl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(),
                Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                              width: 156,
                              height: 156,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.primary.withValues(
                                  alpha: 0.08,
                                ),
                              ),
                            )
                            .animate(
                              onPlay: (controller) =>
                                  controller.repeat(reverse: true),
                            )
                            .scale(
                              begin: const Offset(0.92, 0.92),
                              end: const Offset(1.08, 1.08),
                              duration: 2.seconds,
                            ),
                        Container(
                          width: 112,
                          height: 112,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceCard,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.emeraldBorder,
                              width: 1.5,
                            ),
                            boxShadow: AppColors.heroShadow,
                          ),
                          child: Icon(
                            isUpdateRequired
                                ? Icons.rocket_launch_rounded
                                : Icons.construction_rounded,
                            size: 48,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    )
                    .animate()
                    .fade(duration: 600.ms)
                    .slideY(begin: 0.08, end: 0, curve: Curves.easeOutCubic),
                const SizedBox(height: AppDimens.xxl),
                Text(
                      isUpdateRequired
                          ? 'Pembaruan Penting!'
                          : 'Sedang Dipelihara',
                      style: AppStyles.heading1.copyWith(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    )
                    .animate()
                    .fade(delay: 150.ms, duration: 500.ms)
                    .slideY(begin: 0.08, end: 0, curve: Curves.easeOutQuad),
                const SizedBox(height: AppDimens.md),
                Text(
                      isUpdateRequired
                          ? 'Versi terbaru aplikasi Cuan Track sudah tersedia! Yuk perbarui sekarang untuk menikmati fitur baru dan pengalaman yang lebih mulus.'
                          : 'Kami sedang melakukan pemeliharaan sistem berkala untuk meningkatkan keamanan dan kecepatan. Silakan coba beberapa saat lagi.',
                      style: AppStyles.bodyTextSecondary.copyWith(height: 1.6),
                      textAlign: TextAlign.center,
                    )
                    .animate()
                    .fade(delay: 280.ms, duration: 500.ms)
                    .slideY(begin: 0.08, end: 0, curve: Curves.easeOutQuad),
                const Spacer(),
                CustomButton(
                  text: isUpdateRequired
                      ? 'Perbarui Sekarang'
                      : 'Hubungi Bantuan',
                  usePill: true,
                  height: AppDimens.buttonHeightL,
                  gradient: AppColors.primaryButtonGradient,
                  onPressed: _handleAction,
                ),
                const SizedBox(height: AppDimens.xl),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
