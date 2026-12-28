import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/constants/app_dimens.dart';
import '../../../../core/constants/app_assets.dart';

class MapsTimelineBottomSheet extends StatelessWidget {
  const MapsTimelineBottomSheet({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppDimens.radiusXL),
        ),
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AppDimens.s12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.hairlineStrong,
                borderRadius: BorderRadius.circular(AppDimens.radiusPill),
              ),
            ),
            const SizedBox(height: AppDimens.lg),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimens.lg),
              child: Row(
                children: [
                  SvgPicture.asset(
                    AppAssets.iconMaps,
                    width: 24,
                    height: 24,
                    colorFilter: ColorFilter.mode(
                      AppColors.primary,
                      BlendMode.srcIn,
                    ),
                  ),
                  const SizedBox(width: AppDimens.sm),
                  Expanded(
                    child: Text(
                      'Linimasa Perjalanan Keuangan',
                      style: AppStyles.heading3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimens.md),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.lg,
                  vertical: AppDimens.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTimelineItem(
                      title: 'Pencapaian Bulan Ini',
                      subtitle: '+ 2.5% peningkatan saldo',
                      date: 'Saat Ini',
                      icon: Icons.flag_rounded,
                      color: AppColors.positive,
                      isFirst: true,
                      isLast: false,
                    ),
                    _buildTimelineItem(
                      title: 'Target Tabungan Tercapai',
                      subtitle: 'Dana Darurat terkumpul',
                      date: 'Minggu Lalu',
                      icon: Icons.savings_rounded,
                      color: AppColors.info,
                      isFirst: false,
                      isLast: false,
                    ),
                    _buildTimelineItem(
                      title: 'Mulai Mencatat',
                      subtitle: 'Langkah pertama mengelola cuan',
                      date: 'Bulan Lalu',
                      icon: Icons.play_arrow_rounded,
                      color: AppColors.warning,
                      isFirst: false,
                      isLast: true,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppDimens.md),
          ],
        ),
      ),
    );
  }

  Widget _buildTimelineItem({
    required String title,
    required String subtitle,
    required String date,
    required IconData icon,
    required Color color,
    required bool isFirst,
    required bool isLast,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 36,
            child: Column(
              children: [
                if (!isFirst)
                  Expanded(
                    child: Container(width: 2, color: AppColors.hairlineStrong),
                  )
                else
                  const SizedBox(height: 16),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 1.5),
                  ),
                  child: Icon(icon, size: 16, color: color),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2, color: AppColors.hairlineStrong),
                  )
                else
                  const SizedBox(height: 16),
              ],
            ),
          ),
          const SizedBox(width: AppDimens.md),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 12, bottom: AppDimens.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    date,
                    style: AppStyles.caption.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppDimens.md),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSection,
                      borderRadius: BorderRadius.circular(AppDimens.radiusM),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppStyles.bodyMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(subtitle, style: AppStyles.caption),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
