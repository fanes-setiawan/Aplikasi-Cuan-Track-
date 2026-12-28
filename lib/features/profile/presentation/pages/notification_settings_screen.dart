import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/fintech_components.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  bool _dailyReminder = true;
  bool _monthlyReport = true;
  bool _promoOffer = false;
  bool _financialTips = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _dailyReminder = prefs.getBool('dailyReminder') ?? true;
      _monthlyReport = prefs.getBool('monthlyReport') ?? true;
      _promoOffer = prefs.getBool('promoOffer') ?? false;
      _financialTips = prefs.getBool('financialTips') ?? true;
    });
  }

  Future<void> _saveSetting(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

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
              size: 20,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          centerTitle: true,
          title: Text('Pengaturan Notifikasi', style: AppStyles.heading3),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppDimens.md,
            AppDimens.md,
            AppDimens.md,
            AppDimens.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FintechSectionHeader(title: 'Preferensi Notifikasi'),
              const SizedBox(height: AppDimens.s12),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceSection,
                  borderRadius: BorderRadius.circular(AppDimens.radiusXL),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppDimens.radiusXL),
                  child: Column(
                    children: [
                      _buildNotificationItem(
                        icon: Icons.notifications_active_outlined,
                        title: 'Pengingat Harian',
                        subtitle:
                            'Ingatkan untuk mencatat transaksi setiap hari',
                        value: _dailyReminder,
                        onChanged: (val) {
                          setState(() => _dailyReminder = val);
                          _saveSetting('dailyReminder', val);
                        },
                        iconColor: AppColors.warning,
                      ),
                      const FintechHairlineDivider(indent: 68),
                      _buildNotificationItem(
                        icon: Icons.assessment_outlined,
                        title: 'Laporan Bulanan',
                        subtitle:
                            'Dapatkan ringkasan keuangan setiap akhir bulan',
                        value: _monthlyReport,
                        onChanged: (val) {
                          setState(() => _monthlyReport = val);
                          _saveSetting('monthlyReport', val);
                        },
                        iconColor: AppColors.info,
                      ),
                      const FintechHairlineDivider(indent: 68),
                      _buildNotificationItem(
                        icon: Icons.local_offer_outlined,
                        title: 'Promo & Penawaran',
                        subtitle: 'Update promo menarik dan fitur baru kami',
                        value: _promoOffer,
                        onChanged: (val) {
                          setState(() => _promoOffer = val);
                          _saveSetting('promoOffer', val);
                        },
                        iconColor: AppColors.purple,
                      ),
                      const FintechHairlineDivider(indent: 68),
                      _buildNotificationItem(
                        icon: Icons.lightbulb_outline_rounded,
                        title: 'Tips Keuangan',
                        subtitle: 'Tips cerdas mengelola keuangan pribadi Anda',
                        value: _financialTips,
                        onChanged: (val) {
                          setState(() => _financialTips = val);
                          _saveSetting('financialTips', val);
                        },
                        iconColor: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppDimens.md),
              Container(
                padding: const EdgeInsets.all(AppDimens.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSection,
                  borderRadius: BorderRadius.circular(AppDimens.radiusL),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.textSecondary,
                      size: 18,
                    ),
                    const SizedBox(width: AppDimens.s12),
                    Expanded(
                      child: Text(
                        'Preferensi notifikasi disimpan secara lokal pada perangkat ini dan dapat diubah kapan saja.',
                        style: AppStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required Color iconColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.md,
        vertical: AppDimens.s12,
      ),
      child: Row(
        children: [
          FintechIconBadge(
            icon: icon,
            color: iconColor,
            size: 42,
            iconSize: 20,
          ),
          const SizedBox(width: AppDimens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppStyles.bodyMedium),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppStyles.caption.copyWith(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppDimens.sm),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: AppColors.primary,
            inactiveThumbColor: AppColors.textMuted,
            inactiveTrackColor: AppColors.surfaceElevated,
          ),
        ],
      ),
    );
  }
}
