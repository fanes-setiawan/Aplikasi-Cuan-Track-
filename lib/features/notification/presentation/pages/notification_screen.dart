import 'package:flutter/material.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/fintech_components.dart';

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textPrimary,
              size: AppDimens.iconM,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text('Notifikasi', style: AppStyles.heading2),
          actions: [
            TextButton(
              onPressed: () {},
              child: Text(
                'Tandai Dibaca',
                style: AppStyles.caption.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: AppDimens.sm),
          ],
        ),
        body: AnimationLimiter(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppDimens.screenHorizontal,
              AppDimens.sm,
              AppDimens.screenHorizontal,
              AppDimens.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: AnimationConfiguration.toStaggeredList(
                duration: AppDimens.durationEnter,
                childAnimationBuilder: (widget) => SlideAnimation(
                  verticalOffset: 10.0,
                  curve: AppMotion.curveStandard,
                  child: FadeInAnimation(
                    curve: AppMotion.curveStandard,
                    child: widget,
                  ),
                ),
                children: [
                  const FintechSectionHeader(title: 'Terbaru'),
                  const SizedBox(height: AppDimens.s12),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSection,
                      borderRadius: BorderRadius.circular(AppDimens.radiusXL),
                    ),
                    child: Column(
                      children: [
                        _buildNotificationItem(
                          title: 'Peringatan Anggaran',
                          description:
                              'Peringatan: Anggaran Makan Siang terpakai 80%.',
                          time: 'Baru saja',
                          icon: Icons.notifications_active_outlined,
                          iconColor: AppColors.warning,
                          isUnread: true,
                        ),
                        const FintechHairlineDivider(indent: 68),
                        _buildNotificationItem(
                          title: 'Laporan Mingguan',
                          description:
                              'Laporan Mingguan: Lihat ringkasan keuanganmu!',
                          time: '2j lalu',
                          icon: Icons.description_outlined,
                          iconColor: AppColors.info,
                          isUnread: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDimens.lg),
                  const FintechSectionHeader(title: 'Minggu Ini'),
                  const SizedBox(height: AppDimens.s12),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSection,
                      borderRadius: BorderRadius.circular(AppDimens.radiusXL),
                    ),
                    child: Column(
                      children: [
                        _buildNotificationItem(
                          title: 'Pengingat Catatan',
                          description:
                              'Ingat: Catat pengeluaran kopimu tadi pagi.',
                          time: 'Senin, 09:00',
                          icon: Icons.edit_note_rounded,
                          iconColor: AppColors.positive,
                        ),
                        const FintechHairlineDivider(indent: 68),
                        _buildNotificationItem(
                          title: 'Transaksi Berhasil',
                          description:
                              'Transfer ke Tabungan Masa Depan telah berhasil diproses.',
                          time: 'Minggu, 18:30',
                          icon: Icons.account_balance_wallet_outlined,
                          iconColor: AppColors.positive,
                        ),
                        const FintechHairlineDivider(indent: 68),
                        _buildNotificationItem(
                          title: 'Tips Keuangan',
                          description:
                              'Kamu menghemat 15% lebih banyak bulan ini dibandingkan bulan lalu! Teruskan!',
                          time: 'Sabtu, 10:15',
                          icon: Icons.insights_rounded,
                          iconColor: AppColors.info,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationItem({
    required String title,
    required String description,
    required String time,
    required IconData icon,
    required Color iconColor,
    bool isUnread = false,
  }) {
    return Padding(
      padding: const EdgeInsets.all(AppDimens.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FintechIconBadge(
            icon: icon,
            color: iconColor,
            size: 40,
            iconSize: 20,
            isCircle: true,
          ),
          const SizedBox(width: AppDimens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: AppStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppDimens.sm),
                    Text(
                      time,
                      style: AppStyles.caption.copyWith(fontSize: 10.5),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        description,
                        style: AppStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                    if (isUnread) ...[
                      const SizedBox(width: AppDimens.sm),
                      Container(
                        margin: const EdgeInsets.only(top: 5),
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
