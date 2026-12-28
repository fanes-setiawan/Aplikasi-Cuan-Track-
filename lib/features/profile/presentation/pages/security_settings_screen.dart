// ignore_for_file: use_build_context_synchronously

import 'package:cuan_track/features/auth/presentation/pages/change_pin_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/services/data_migration_service.dart';
import '../../../../core/services/pin_security_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/fintech_components.dart';
import 'biometric_activation_screen.dart';

class SecuritySettingsScreen extends StatefulWidget {
  final String? userIdOverride;
  final PinSecurityService? pinSecurityServiceOverride;

  const SecuritySettingsScreen({
    super.key,
    this.userIdOverride,
    this.pinSecurityServiceOverride,
  });

  @override
  State<SecuritySettingsScreen> createState() => _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState extends State<SecuritySettingsScreen> {
  bool _pinEnabled = false;
  bool _biometricEnabled = false;
  String _autoLockDuration = 'Segera';
  bool _isMigrating = false;

  PinSecurityService get _pinSecurity =>
      widget.pinSecurityServiceOverride ?? PinSecurityService.instance;

  String? get _resolvedUid =>
      widget.userIdOverride ?? FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final uid = _resolvedUid;
    if (uid == null || uid.isEmpty) return;
    final pinEnabled = await _pinSecurity.isPinEnabled(uid);
    final biometricEnabled = await _pinSecurity.isBiometricEnabled(uid);
    final autoLockDuration = await _pinSecurity.getAutoLockDuration(uid);
    if (!mounted) return;
    setState(() {
      _pinEnabled = pinEnabled;
      _biometricEnabled = biometricEnabled;
      _autoLockDuration = autoLockDuration;
    });
  }

  Future<void> _runDataEncryptionMigration() async {
    final String? uid =
        widget.userIdOverride ?? FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      AppHelpers.showSnackBar(context, 'Silakan login terlebih dahulu');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimens.radiusL),
          side: BorderSide(color: AppColors.hairlineStrong),
        ),
        title: Row(
          children: [
            FintechIconBadge(
              icon: Icons.enhanced_encryption_outlined,
              color: AppColors.info,
              size: 38,
              iconSize: 20,
            ),
            const SizedBox(width: AppDimens.s12),
            Expanded(
              child: Text('Enkripsi Semua Data', style: AppStyles.heading3),
            ),
          ],
        ),
        content: Text(
          'Proses ini akan memindai seluruh data transaksi, utang, anggaran, dan tabungan Anda di cloud lalu mengenkripsinya dengan aman.',
          style: AppStyles.bodyTextSecondary,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Batal',
              style: AppStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppDimens.radiusM),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Mulai Enkripsi',
              style: AppStyles.bodyMedium.copyWith(color: AppColors.onPrimary),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isMigrating = true);
    try {
      final migrator = DataMigrationService();
      final res = await migrator.migrateUserData(uid);
      final total = res.values.fold<int>(0, (prev, el) => prev + el);
      if (mounted) {
        AppHelpers.showSnackBar(
          context,
          'Berhasil! $total dokumen telah dienkripsi dengan aman.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppHelpers.showSnackBar(context, 'Gagal mengenkripsi data: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isMigrating = false);
      }
    }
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
          title: Text('Keamanan', style: AppStyles.heading3),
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
              const FintechSectionHeader(title: 'Akses & Penguncian'),
              const SizedBox(height: AppDimens.s12),
              FintechCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _buildSecurityToggleItem(
                      icon: Icons.lock_outline_rounded,
                      title: 'Kunci PIN',
                      subtitle: 'Minta PIN saat aplikasi dibuka',
                      value: _pinEnabled,
                      onChanged: (val) async {
                        final uid = _resolvedUid;
                        if (uid == null || uid.isEmpty) {
                          AppHelpers.showSnackBar(
                            context,
                            'Silakan login terlebih dahulu',
                            isError: true,
                          );
                          return;
                        }
                        if (val) {
                          final hasPin = await _pinSecurity.hasConfiguredPin(
                            uid,
                          );
                          if (!hasPin) {
                            if (mounted) {
                              final result = await Navigator.push(
                                context,
                                AppMotion.route(
                                  ChangePinScreen(
                                    userIdOverride: widget.userIdOverride,
                                    pinSecurityServiceOverride:
                                        widget.pinSecurityServiceOverride,
                                  ),
                                ),
                              );
                              if (result == true) {
                                setState(() => _pinEnabled = true);
                              }
                            }
                            return;
                          }
                        }
                        setState(() => _pinEnabled = val);
                        await _pinSecurity.setPinEnabled(uid, val);
                      },
                      iconColor: AppColors.primary,
                    ),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: AppColors.hairline,
                      indent: 68,
                    ),
                    _buildSecurityActionItem(
                      icon: Icons.pin_outlined,
                      title: 'Ubah PIN',
                      subtitle: 'Ganti kode akses keamanan Anda',
                      onTap: () {
                        Navigator.push(
                          context,
                          AppMotion.route(
                            ChangePinScreen(
                              userIdOverride: widget.userIdOverride,
                              pinSecurityServiceOverride:
                                  widget.pinSecurityServiceOverride,
                            ),
                          ),
                        );
                      },
                      iconColor: AppColors.primary,
                    ),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: AppColors.hairline,
                      indent: 68,
                    ),
                    _buildSecurityToggleItem(
                      icon: Icons.fingerprint_rounded,
                      title: 'Sidik Jari / Face ID',
                      subtitle: 'Login lebih cepat dan aman',
                      value: _biometricEnabled,
                      onChanged: (val) async {
                        final uid = _resolvedUid;
                        if (uid == null || uid.isEmpty) {
                          AppHelpers.showSnackBar(
                            context,
                            'Silakan login terlebih dahulu',
                            isError: true,
                          );
                          return;
                        }
                        if (val) {
                          final result = await Navigator.push(
                            context,
                            AppMotion.route(
                              BiometricActivationScreen(
                                userIdOverride: widget.userIdOverride,
                                pinSecurityServiceOverride:
                                    widget.pinSecurityServiceOverride,
                              ),
                            ),
                          );
                          if (result == true) {
                            setState(() => _biometricEnabled = true);
                            AppHelpers.showSnackBar(
                              context,
                              'Autentikasi biometrik diaktifkan',
                            );
                          }
                        } else {
                          setState(() => _biometricEnabled = false);
                          await _pinSecurity.setBiometricEnabled(uid, false);
                        }
                      },
                      iconColor: AppColors.positive,
                    ),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: AppColors.hairline,
                      indent: 68,
                    ),
                    _buildSecurityDropdownItem(
                      icon: Icons.timer_outlined,
                      title: 'Otomatis Kunci',
                      subtitle: 'Durasi sebelum terkunci otomatis',
                      iconColor: AppColors.warning,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDimens.lg),
              const FintechSectionHeader(title: 'Privasi & Enkripsi Cloud'),
              const SizedBox(height: AppDimens.s12),
              FintechCard(
                padding: EdgeInsets.zero,
                child: _buildSecurityActionItem(
                  icon: Icons.enhanced_encryption_outlined,
                  title: 'Enkripsi Data Cloud (Migrasi)',
                  subtitle: _isMigrating
                      ? 'Sedang mengenkripsi data lama...'
                      : 'Enkripsi semua data lama di Firebase',
                  onTap: _isMigrating ? () {} : _runDataEncryptionMigration,
                  iconColor: AppColors.info,
                  trailing: _isMigrating
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: AppDimens.lg),
              FintechCard(
                gradient: AppColors.aiAccentGradient,
                borderColor: AppColors.emeraldBorder,
                padding: const EdgeInsets.all(AppDimens.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FintechIconBadge(
                      icon: Icons.verified_user_outlined,
                      color: AppColors.primary,
                      size: 36,
                      iconSize: 18,
                    ),
                    const SizedBox(width: AppDimens.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Perlindungan Enkripsi AES-256',
                            style: AppStyles.bodyMedium.copyWith(
                              color: AppColors.primary,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Kami menggunakan enkripsi tingkat bank untuk memastikan data keuangan Anda tetap aman dan pribadi.',
                            style: AppStyles.caption.copyWith(
                              color: AppColors.textPrimary,
                              height: 1.4,
                            ),
                          ),
                        ],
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

  Widget _buildSecurityToggleItem({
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

  Widget _buildSecurityActionItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color iconColor,
    Widget? trailing,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: AppColors.emeraldTint,
        highlightColor: AppColors.hairline,
        child: Padding(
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
                      style: AppStyles.caption.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppDimens.sm),
              trailing ??
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                    size: AppDimens.iconM,
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSecurityDropdownItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color iconColor,
  }) {
    const List<String> durations = [
      'Segera',
      '15 Detik',
      '1 Menit',
      '5 Menit',
      'Tidak Ada',
    ];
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
          PopupMenuButton<String>(
            color: AppColors.surfaceElevated,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppDimens.radiusM),
              side: BorderSide(color: AppColors.hairlineStrong),
            ),
            onSelected: (String value) async {
              final uid = _resolvedUid;
              setState(() => _autoLockDuration = value);
              if (uid != null && uid.isNotEmpty) {
                await _pinSecurity.setAutoLockDuration(uid, value);
              }
            },
            itemBuilder: (BuildContext context) {
              return durations.map((String duration) {
                final isSelected = duration == _autoLockDuration;
                return PopupMenuItem<String>(
                  value: duration,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        duration,
                        style: AppStyles.bodyText.copyWith(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textPrimary,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                      if (isSelected)
                        Icon(
                          Icons.check_rounded,
                          color: AppColors.primary,
                          size: 16,
                        ),
                    ],
                  ),
                );
              }).toList();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.s12,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: AppColors.emeraldTint,
                borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                border: Border.all(color: AppColors.emeraldBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _autoLockDuration,
                    style: AppStyles.caption.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: AppColors.primary,
                    size: 16,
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
