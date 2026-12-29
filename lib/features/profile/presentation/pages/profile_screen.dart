import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/bloc/theme_cubit.dart';
import '../../../../core/constants/app_dimens.dart';
import '../../../../core/services/ai_tone_service.dart';
import '../../../../core/services/encryption_service.dart';
import '../../../../core/services/remote_config_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/assistant_avatar.dart';
import '../../../../core/widgets/cuan_flow_logo.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../ai_chat/presentation/bloc/ai_chat_bloc.dart';
import '../../../ai_chat/presentation/pages/ai_chat_screen.dart';
import '../../../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../../../features/auth/presentation/bloc/auth_event.dart';
import '../../../../features/auth/presentation/bloc/auth_state.dart';
import '../../../../injection_container.dart';
import '../../../home/presentation/pages/import_excel_screen.dart';
import 'account_info_screen.dart';
import 'custom_categories_screen.dart';
import 'notification_settings_screen.dart';
import 'payment_methods_screen.dart';
import 'security_settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  final String? userNameOverride;
  final String? userEmailOverride;
  final String? userUidOverride;
  final String? userPhotoUrlOverride;
  final bool? isPremiumOverride;
  final String? appVersionOverride;
  final String? supportUrlOverride;
  final VoidCallback? onOpenAssistantOverride;

  const ProfileScreen({
    super.key,
    this.userNameOverride,
    this.userEmailOverride,
    this.userUidOverride,
    this.isPremiumOverride,
    this.userPhotoUrlOverride,
    this.appVersionOverride,
    this.supportUrlOverride,
    this.onOpenAssistantOverride,
  });

  bool get _isOverridden =>
      userUidOverride != null ||
      userEmailOverride != null ||
      isPremiumOverride != null;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final String appVersion = appVersionOverride ?? sl<PackageInfo>().version;
    final String supportUrl =
        supportUrlOverride ?? sl<RemoteConfigService>().supportContactUrl;

    final User? firebaseUser = _isOverridden
        ? null
        : FirebaseAuth.instance.currentUser;
    final String? uid = userUidOverride ?? firebaseUser?.uid;
    final String email =
        userEmailOverride ?? firebaseUser?.email ?? 'Belum login';
    final String name =
        userNameOverride ??
        firebaseUser?.displayName ??
        (email.contains('@') ? email.split('@')[0] : 'Pengguna');
    final String? photoUrl = userPhotoUrlOverride ?? firebaseUser?.photoURL;
    final bool isGoogleLinked =
        firebaseUser?.providerData.any((p) => p.providerId == 'google.com') ??
        false;

    if (isPremiumOverride != null || uid == null) {
      return _buildScaffold(
        context: context,
        uid: uid,
        name: name,
        email: email,
        photoUrl: photoUrl,
        isPremium: isPremiumOverride ?? false,
        isGoogleLinked: isGoogleLinked,
        isStreamLoading: false,
        hasStreamError: false,
        appVersion: appVersion,
        supportUrl: supportUrl,
      );
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data() as Map<String, dynamic>?;
        final isPremium = data?['isPremium'] == true;
        final syncedName = EncryptionService.instance
            .decryptString(data?['name'])
            ?.trim();
        final resolvedName = (syncedName != null && syncedName.isNotEmpty)
            ? syncedName
            : name;
        final isStreamLoading =
            snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData;
        final hasStreamError = snapshot.hasError;

        return _buildScaffold(
          context: context,
          uid: uid,
          name: resolvedName,
          email: email,
          photoUrl: photoUrl,
          isPremium: isPremium,
          isGoogleLinked: isGoogleLinked,
          isStreamLoading: isStreamLoading,
          hasStreamError: hasStreamError,
          appVersion: appVersion,
          supportUrl: supportUrl,
        );
      },
    );
  }

  Widget _buildScaffold({
    required BuildContext context,
    required String? uid,
    required String name,
    required String email,
    required String? photoUrl,
    required bool isPremium,
    required bool isGoogleLinked,
    required bool isStreamLoading,
    required bool hasStreamError,
    required String appVersion,
    required String supportUrl,
  }) {
    final themeCubit = ThemeCubit.maybeOf(context);
    final currentThemeMode = themeCubit?.state ?? AppColors.themeMode;
    final currentThemeLabel = currentThemeMode == AppThemeMode.rosePinkLight
        ? 'Rose Pink'
        : 'Dark Emerald';

    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
          title: Text('Profil', style: AppStyles.heading2),
        ),
        body: BlocListener<AuthBloc, AuthState>(
          listener: (context, state) {
            if (state is AuthActionSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: AppColors.positive,
                ),
              );
            } else if (state is AuthError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: AppColors.negative,
                ),
              );
            }
          },
          child: AnimationLimiter(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppDimens.screenHorizontal,
                AppDimens.sm,
                AppDimens.screenHorizontal,
                AppDimens.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: AnimationConfiguration.toStaggeredList(
                  duration: AppDimens.durationEnter,
                  childAnimationBuilder: (widget) => SlideAnimation(
                    verticalOffset: 8.0,
                    curve: AppMotion.curveStandard,
                    child: FadeInAnimation(
                      curve: AppMotion.curveStandard,
                      child: widget,
                    ),
                  ),
                  children: [
                    _buildProfileHeaderCard(
                      context: context,
                      name: name,
                      email: email,
                      photoUrl: photoUrl,
                      isPremium: isPremium,
                      isGoogleLinked: isGoogleLinked,
                      isStreamLoading: isStreamLoading,
                    ),
                    if (hasStreamError) ...[
                      const SizedBox(height: AppDimens.s12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppDimens.md,
                          vertical: AppDimens.s12,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.warningTint,
                          borderRadius: BorderRadius.circular(
                            AppDimens.radiusL,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              color: AppColors.warning,
                              size: 18,
                            ),
                            const SizedBox(width: AppDimens.sm),
                            Expanded(
                              child: Text(
                                'Gagal memuat status akun terbaru. Menampilkan info tersimpan.',
                                style: AppStyles.caption.copyWith(
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (uid != null && !isPremium) ...[
                      const SizedBox(height: AppDimens.md),
                      _buildCompactUpgradeBanner(context, uid),
                    ],
                    const SizedBox(height: AppDimens.lg),
                    const FintechSectionHeader(title: 'Keuangan & Data'),
                    const SizedBox(height: AppDimens.s12),
                    _buildMenuGroup([
                      _ProfileMenuEntry(
                        icon: Icons.payments_outlined,
                        accentColor: AppColors.info,
                        title: 'Metode Pembayaran',
                        subtitle: 'Dompet, rekening bank, dan e-wallet',
                        onTap: () {
                          Navigator.push(
                            context,
                            AppMotion.route(const PaymentMethodsScreen()),
                          );
                        },
                      ),
                      _ProfileMenuEntry(
                        icon: Icons.category_outlined,
                        accentColor: AppColors.purple,
                        title: 'Kategori Kustom',
                        subtitle: 'Atur kategori pemasukan & pengeluaran',
                        onTap: () {
                          Navigator.push(
                            context,
                            AppMotion.route(const CustomCategoriesScreen()),
                          );
                        },
                      ),
                      _ProfileMenuEntry(
                        icon: Icons.file_upload_outlined,
                        accentColor: AppColors.warning,
                        title: 'Import Transaksi Excel',
                        subtitle: 'Impor riwayat dari berkas .xlsx',
                        onTap: () {
                          Navigator.push(
                            context,
                            AppMotion.route(const ImportExcelScreen()),
                          );
                        },
                      ),
                    ]),
                    const SizedBox(height: AppDimens.lg),
                    const FintechSectionHeader(title: 'Preferensi'),
                    const SizedBox(height: AppDimens.s12),
                    _buildPreferencesGroup(
                      context: context,
                      currentThemeLabel: currentThemeLabel,
                    ),
                    const SizedBox(height: AppDimens.lg),
                    const FintechSectionHeader(title: 'Lainnya'),
                    const SizedBox(height: AppDimens.s12),
                    _buildMenuGroup([
                      _ProfileMenuEntry(
                        icon: Icons.help_outline_rounded,
                        accentColor: AppColors.textSecondary,
                        title: 'Bantuan',
                        subtitle: 'Hubungi tim dukungan Cuan Track',
                        onTap: () => _openSupportUrl(context, supportUrl),
                      ),
                      _ProfileMenuEntry(
                        icon: Icons.logout_rounded,
                        accentColor: AppColors.negative,
                        title: 'Keluar',
                        subtitle: 'Akhiri sesi pada perangkat ini',
                        titleColor: AppColors.negative,
                        onTap: () => _showLogoutDialog(context),
                      ),
                    ]),
                    const SizedBox(height: AppDimens.lg),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppDimens.s12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSection,
                          borderRadius: BorderRadius.circular(
                            AppDimens.radiusPill,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CuanFlowLogo(size: 16),
                            const SizedBox(width: 6),
                            Text(
                              'VERSI $appVersion',
                              style: AppStyles.metaMono.copyWith(
                                color: AppColors.textMuted,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _extractInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'P';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  void _openAccountInfo(BuildContext context, {required bool isGoogleLinked}) {
    Navigator.push(
      context,
      AppMotion.route(
        AccountInfoScreen(
          initialName: userNameOverride,
          initialEmail: userEmailOverride,
          photoUrlOverride: userPhotoUrlOverride,
          isGoogleLinkedOverride: _isOverridden ? isGoogleLinked : null,
        ),
      ),
    );
  }

  void _openAssistantChat(BuildContext context) {
    if (onOpenAssistantOverride != null) {
      onOpenAssistantOverride!();
      return;
    }
    Navigator.push(
      context,
      AppMotion.route(
        BlocProvider(
          create: (_) => sl<AIChatBloc>(),
          child: const AIChatScreen(),
        ),
      ),
    );
  }

  Widget _buildProfileHeaderCard({
    required BuildContext context,
    required String name,
    required String email,
    required String? photoUrl,
    required bool isPremium,
    required bool isGoogleLinked,
    required bool isStreamLoading,
  }) {
    final initials = _extractInitials(name);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceSection,
        borderRadius: BorderRadius.circular(AppDimens.radiusXL),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppDimens.radiusXL),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const Key('profile_header_edit_button'),
            onTap: () =>
                _openAccountInfo(context, isGoogleLinked: isGoogleLinked),
            splashColor: AppColors.emeraldTint,
            highlightColor: AppColors.hairline,
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isPremium
                            ? AppColors.warning
                            : AppColors.emeraldBorder,
                        width: 1.8,
                      ),
                    ),
                    child: photoUrl != null
                        ? CircleAvatar(
                            radius: 28,
                            backgroundColor: AppColors.surfaceGlass,
                            backgroundImage: NetworkImage(photoUrl),
                          )
                        : Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: AppColors.primaryButtonGradient,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              initials,
                              style: AppStyles.heading2.copyWith(
                                color: AppColors.onPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: AppDimens.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: AppStyles.heading3.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          email,
                          style: AppStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        if (isStreamLoading)
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          )
                        else if (isPremium)
                          GestureDetector(
                            key: const Key('profile_premium_badge'),
                            onTap: () => _showPremiumStatusSheet(context),
                            child: FintechStatusBadge(
                              label: 'Premium',
                              color: AppColors.warning,
                              icon: Icons.workspace_premium_rounded,
                            ),
                          )
                        else
                          FintechStatusBadge(
                            label: 'Reguler',
                            color: AppColors.textSecondary,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppDimens.sm),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                    size: AppDimens.iconM,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactUpgradeBanner(BuildContext context, String uid) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.aiAccentGradient,
        borderRadius: BorderRadius.circular(AppDimens.radiusXL),
        border: Border.all(color: AppColors.emeraldBorder),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppDimens.radiusXL),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const Key('profile_upgrade_banner'),
            onTap: () => _showUpgradeBottomSheet(context, uid),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.md,
                vertical: AppDimens.s12,
              ),
              child: Row(
                children: [
                  FintechIconBadge(
                    icon: Icons.workspace_premium_rounded,
                    color: AppColors.warning,
                    size: 38,
                    iconSize: 20,
                    isCircle: true,
                  ),
                  const SizedBox(width: AppDimens.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cuan Track Premium',
                          style: AppStyles.bodyMedium.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Bebas iklan & analisis prioritas',
                          style: AppStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppDimens.sm),
                  FintechStatusBadge(
                    label: 'Upgrade',
                    color: AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreferencesGroup({
    required BuildContext context,
    required String currentThemeLabel,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceSection,
        borderRadius: BorderRadius.circular(AppDimens.radiusXL),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppDimens.radiusXL),
        child: Column(
          children: [
            ValueListenableBuilder<CuanAiTone>(
              valueListenable: AIToneService.instance.toneNotifier,
              builder: (context, selectedTone, _) {
                return _buildActionRow(
                  key: const Key('profile_assistant_menu_row'),
                  leading: const AssistantAvatar(size: 40),
                  title: 'Asisten Keuangan',
                  subtitle: 'Gaya bicara: ${selectedTone.label}',
                  onTap: () => _showAssistantBottomSheet(context),
                );
              },
            ),
            const FintechHairlineDivider(indent: 68),
            _buildActionRow(
              key: const Key('profile_theme_menu_row'),
              icon: Icons.palette_outlined,
              accentColor: AppColors.primary,
              title: 'Tema Aplikasi',
              subtitle: currentThemeLabel,
              onTap: () => _showThemeBottomSheet(context),
            ),
            const FintechHairlineDivider(indent: 68),
            _buildActionRow(
              icon: Icons.notifications_none_rounded,
              accentColor: AppColors.warning,
              title: 'Notifikasi',
              subtitle: 'Pengingat harian & laporan bulanan',
              onTap: () {
                Navigator.push(
                  context,
                  AppMotion.route(const NotificationSettingsScreen()),
                );
              },
            ),
            const FintechHairlineDivider(indent: 68),
            _buildActionRow(
              icon: Icons.fingerprint_rounded,
              accentColor: AppColors.primary,
              title: 'Keamanan (Fingerprint/PIN)',
              subtitle: 'Kunci PIN, biometrik, dan enkripsi cloud',
              onTap: () {
                Navigator.push(
                  context,
                  AppMotion.route(
                    SecuritySettingsScreen(userIdOverride: userUidOverride),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showConsistentSheet({
    required BuildContext context,
    required Widget leading,
    required String title,
    String? subtitle,
    required WidgetBuilder bodyBuilder,
  }) {
    final themeCubit = ThemeCubit.maybeOf(context, listen: false);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        Widget buildSheetBody(BuildContext innerContext) {
          return Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppDimens.radiusXL),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.only(
                  left: AppDimens.lg,
                  right: AppDimens.lg,
                  top: AppDimens.s12,
                  bottom:
                      MediaQuery.of(innerContext).viewInsets.bottom +
                      AppDimens.lg,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.hairlineStrong,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppDimens.md),
                      Row(
                        children: [
                          leading,
                          const SizedBox(width: AppDimens.s12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(title, style: AppStyles.heading3),
                                if (subtitle != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    subtitle,
                                    style: AppStyles.caption.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(innerContext),
                            icon: Icon(
                              Icons.close_rounded,
                              color: AppColors.textSecondary,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimens.md),
                      bodyBuilder(innerContext),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        if (themeCubit == null) {
          return buildSheetBody(sheetContext);
        }
        return BlocBuilder<ThemeCubit, AppThemeMode>(
          bloc: themeCubit,
          builder: (innerContext, _) => buildSheetBody(innerContext),
        );
      },
    );
  }

  void _showThemeBottomSheet(BuildContext context) {
    final themeCubit = ThemeCubit.maybeOf(context, listen: false);
    _showConsistentSheet(
      context: context,
      leading: FintechIconBadge(
        icon: Icons.palette_outlined,
        color: AppColors.primary,
        size: 40,
        iconSize: 20,
        isCircle: true,
      ),
      title: 'Tema Aplikasi',
      subtitle: 'Ubah tampilan kapan saja tanpa memengaruhi data',
      bodyBuilder: (sheetContext) {
        Widget buildOptions(AppThemeMode currentMode) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildThemeOptionTile(
                  key: const Key('theme_option_rose_pink_light'),
                  label: 'Rose Pink',
                  subtitle: 'Cerah & lembut',
                  isSelected: currentMode == AppThemeMode.rosePinkLight,
                  previewGradient: const LinearGradient(
                    colors: [Color(0xFFFFEAF3), Color(0xFFFFC2DF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  accentColor: const Color(0xFFE11D62),
                  onTap: () => themeCubit?.setTheme(AppThemeMode.rosePinkLight),
                ),
              ),
              const SizedBox(width: AppDimens.s12),
              Expanded(
                child: _buildThemeOptionTile(
                  key: const Key('theme_option_dark_emerald'),
                  label: 'Dark Emerald',
                  subtitle: 'Gelap & elegan',
                  isSelected: currentMode == AppThemeMode.darkEmerald,
                  previewGradient: const LinearGradient(
                    colors: [Color(0xFF1A2B24), Color(0xFF121315)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  accentColor: const Color(0xFF10B981),
                  onTap: () => themeCubit?.setTheme(AppThemeMode.darkEmerald),
                ),
              ),
            ],
          );
        }

        if (themeCubit == null) {
          return buildOptions(AppColors.themeMode);
        }
        return BlocBuilder<ThemeCubit, AppThemeMode>(
          bloc: themeCubit,
          builder: (_, mode) => buildOptions(mode),
        );
      },
    );
  }

  Widget _buildThemeOptionTile({
    required Key key,
    required String label,
    required String subtitle,
    required bool isSelected,
    required Gradient previewGradient,
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    return AppInteractiveScale(
      key: key,
      onTap: onTap,
      enableHaptics: true,
      pressedScale: 0.97,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.curveStandard,
        padding: const EdgeInsets.all(AppDimens.s12),
        decoration: BoxDecoration(
          color: isSelected
              ? (AppColors.isLight
                    ? AppColors.emeraldMuted
                    : AppColors.emeraldTint)
              : AppColors.surfaceSection,
          borderRadius: BorderRadius.circular(AppDimens.radiusL),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.hairline,
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 44,
                  height: 28,
                  decoration: BoxDecoration(
                    gradient: previewGradient,
                    borderRadius: BorderRadius.circular(AppDimens.radiusS + 2),
                    border: Border.all(color: AppColors.hairline),
                  ),
                  child: Center(
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                AnimatedScale(
                  scale: isSelected ? 1.0 : 0.85,
                  duration: AppMotion.fast,
                  child: Icon(
                    isSelected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: isSelected ? AppColors.primary : AppColors.textMuted,
                    size: 18,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimens.s12),
            Text(
              label,
              style: AppStyles.bodyMedium.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
              softWrap: true,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: AppStyles.caption.copyWith(
                color: AppColors.textSecondary,
                fontSize: 11.5,
              ),
              softWrap: true,
            ),
          ],
        ),
      ),
    );
  }

  void _showAssistantBottomSheet(BuildContext context) {
    _showConsistentSheet(
      context: context,
      leading: const AssistantAvatar(size: 40),
      title: 'Asisten Keuangan',
      subtitle: 'Atur gaya bicara atau mulai percakapan',
      bodyBuilder: (sheetContext) {
        return ValueListenableBuilder<CuanAiTone>(
          valueListenable: AIToneService.instance.toneNotifier,
          builder: (_, selectedTone, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CustomButton(
                  key: const Key('profile_open_assistant_button'),
                  text: 'Buka Asisten Keuangan',
                  usePill: true,
                  height: 44,
                  gradient: AppColors.primaryButtonGradient,
                  icon: Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: AppColors.onPrimary,
                    size: 18,
                  ),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _openAssistantChat(context);
                  },
                ),
                const SizedBox(height: AppDimens.md),
                Text(
                  'Gaya Bicara',
                  style: AppStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppDimens.sm),
                for (int i = 0; i < CuanAiTone.values.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppDimens.sm),
                  _buildAiToneOptionRow(
                    tone: CuanAiTone.values[i],
                    isSelected: selectedTone == CuanAiTone.values[i],
                  ),
                ],
                const SizedBox(height: AppDimens.md),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppDimens.s12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSection,
                    borderRadius: BorderRadius.circular(AppDimens.radiusL),
                    border: Border.all(color: AppColors.hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 14,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Contoh respons',
                            style: AppStyles.caption.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      AppValueSwitcher(
                        child: Text(
                          selectedTone.previewQuote,
                          key: ValueKey<String>(selectedTone.storageKey),
                          style: AppStyles.bodyTextSecondary.copyWith(
                            color: AppColors.textPrimary,
                            fontStyle: FontStyle.italic,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildAiToneOptionRow({
    required CuanAiTone tone,
    required bool isSelected,
  }) {
    return AppInteractiveScale(
      key: ValueKey<String>('ai_tone_${tone.storageKey}'),
      onTap: () => AIToneService.instance.setTone(tone),
      enableHaptics: true,
      pressedScale: 0.98,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.curveStandard,
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimens.s12,
          vertical: AppDimens.s12,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? (AppColors.isLight
                    ? AppColors.emeraldMuted
                    : AppColors.emeraldTint)
              : AppColors.surfaceSection,
          borderRadius: BorderRadius.circular(AppDimens.radiusL),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.hairline,
            width: isSelected ? 1.6 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                isSelected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: isSelected ? AppColors.primary : AppColors.textMuted,
                size: 18,
              ),
            ),
            const SizedBox(width: AppDimens.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        tone.label,
                        style: AppStyles.bodyMedium.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (tone.badge != null)
                        FintechStatusBadge(
                          label: tone.badge!,
                          color: AppColors.primary,
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tone.description,
                    style: AppStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPremiumStatusSheet(BuildContext context) {
    _showConsistentSheet(
      context: context,
      leading: FintechIconBadge(
        icon: Icons.workspace_premium_rounded,
        color: AppColors.warning,
        size: 40,
        iconSize: 22,
        isCircle: true,
      ),
      title: 'Cuan Premium Aktif',
      subtitle: 'Seluruh fitur eksklusif sudah terbuka',
      bodyBuilder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildBenefitItem(
            Icons.block_rounded,
            'Bebas Iklan',
            'Catat keuangan lebih fokus tanpa gangguan iklan.',
          ),
          const SizedBox(height: AppDimens.s12),
          _buildBenefitItem(
            Icons.bolt_rounded,
            'Asisten Keuangan Prioritas',
            'Respons percakapan dan analisis finansial lebih cepat.',
          ),
          const SizedBox(height: AppDimens.s12),
          _buildBenefitItem(
            Icons.analytics_outlined,
            'Analisis Finansial Lengkap',
            'Akses penuh laporan pengeluaran dan perbandingan bulanan.',
          ),
        ],
      ),
    );
  }

  Widget _buildMenuGroup(List<_ProfileMenuEntry> entries) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceSection,
        borderRadius: BorderRadius.circular(AppDimens.radiusXL),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppDimens.radiusXL),
        child: Column(
          children: [
            for (int i = 0; i < entries.length; i++) ...[
              _buildActionRow(
                icon: entries[i].icon,
                accentColor: entries[i].accentColor,
                title: entries[i].title,
                subtitle: entries[i].subtitle,
                titleColor: entries[i].titleColor,
                onTap: entries[i].onTap,
              ),
              if (i < entries.length - 1)
                const FintechHairlineDivider(indent: 68),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActionRow({
    Key? key,
    IconData? icon,
    Color? accentColor,
    Widget? leading,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color? titleColor,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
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
              leading ??
                  FintechIconBadge(
                    icon: icon ?? Icons.circle_outlined,
                    color: accentColor ?? AppColors.primary,
                    size: 40,
                    iconSize: 20,
                  ),
              const SizedBox(width: AppDimens.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppStyles.bodyMedium.copyWith(
                        color: titleColor ?? AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppStyles.caption.copyWith(
                        color: AppColors.textMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppDimens.sm),
              Icon(
                Icons.chevron_right_rounded,
                color:
                    titleColor?.withValues(alpha: 0.7) ?? AppColors.textMuted,
                size: AppDimens.iconM,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openSupportUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Tidak dapat membuka: $url')));
      }
    }
  }

  void _showUpgradeBottomSheet(BuildContext context, String uid) {
    bool isLoading = false;
    _showConsistentSheet(
      context: context,
      leading: FintechIconBadge(
        icon: Icons.workspace_premium_rounded,
        color: AppColors.warning,
        size: 40,
        iconSize: 22,
        isCircle: true,
      ),
      title: 'Bergabung ke Premium',
      subtitle: 'Buka seluruh fitur eksklusif Cuan Track',
      bodyBuilder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildBenefitItem(
                  Icons.block_rounded,
                  'Bebas Iklan',
                  'Catat keuangan bersih tanpa jeda iklan.',
                ),
                const SizedBox(height: AppDimens.s12),
                _buildBenefitItem(
                  Icons.bolt_rounded,
                  'Asisten Keuangan Prioritas',
                  'Analisis obrolan asisten lebih responsif.',
                ),
                const SizedBox(height: AppDimens.s12),
                _buildBenefitItem(
                  Icons.analytics_outlined,
                  'Analisis Finansial Plus',
                  'Laporan analisis pengeluaran tak terbatas.',
                ),
                const SizedBox(height: AppDimens.s20),
                FintechCard(
                  color: AppColors.surfaceElevated,
                  borderColor: AppColors.warning.withValues(alpha: 0.45),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Akses Premium Bulanan',
                              style: AppStyles.bodyMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Batalkan kapan saja.',
                              style: AppStyles.caption,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppDimens.s12),
                      Text(
                        'Rp 29.000 / bln',
                        style: AppStyles.figureLarge.copyWith(
                          fontSize: 15,
                          color: AppColors.warning,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimens.lg),
                SizedBox(
                  width: double.infinity,
                  height: AppDimens.buttonHeightM,
                  child: ElevatedButton(
                    onPressed: isLoading
                        ? null
                        : () async {
                            setSheetState(() => isLoading = true);

                            // Simulasi pembayaran 2 detik (alur lama dipertahankan)
                            await Future.delayed(const Duration(seconds: 2));

                            try {
                              await FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(uid)
                                  .set({
                                    'isPremium': true,
                                    'upgradedAt': FieldValue.serverTimestamp(),
                                  }, SetOptions(merge: true));

                              if (sheetContext.mounted) {
                                Navigator.pop(sheetContext);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Text(
                                      'Akun berhasil di-upgrade ke Premium',
                                    ),
                                    backgroundColor: AppColors.positive,
                                  ),
                                );
                              }
                            } catch (e) {
                              if (sheetContext.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Gagal melakukan upgrade: $e',
                                    ),
                                    backgroundColor: AppColors.negative,
                                  ),
                                );
                              }
                            } finally {
                              if (sheetContext.mounted) {
                                setSheetState(() => isLoading = false);
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      disabledBackgroundColor: AppColors.emeraldMuted,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          AppDimens.radiusPill,
                        ),
                      ),
                    ),
                    child: isLoading
                        ? SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: AppColors.onPrimary,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Text(
                            'Aktifkan Cuan Premium',
                            style: AppStyles.buttonText,
                          ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildBenefitItem(IconData icon, String title, String desc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FintechIconBadge(
          icon: icon,
          color: AppColors.primary,
          size: 34,
          iconSize: 18,
        ),
        const SizedBox(width: AppDimens.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppStyles.bodyMedium.copyWith(fontSize: 13.5)),
              const SizedBox(height: 2),
              Text(desc, style: AppStyles.caption),
            ],
          ),
        ),
      ],
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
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
              icon: Icons.logout_rounded,
              color: AppColors.negative,
              size: 38,
              iconSize: 20,
            ),
            const SizedBox(width: AppDimens.s12),
            Expanded(child: Text('Keluar Akun', style: AppStyles.heading3)),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin keluar dari akun ini?',
          style: AppStyles.bodyTextSecondary,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Batal',
              style: AppStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.read<AuthBloc>().add(LogoutEvent());
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.negative,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppDimens.radiusM),
              ),
            ),
            child: Text(
              'Keluar',
              style: AppStyles.bodyMedium.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileMenuEntry {
  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? titleColor;

  const _ProfileMenuEntry({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.titleColor,
  });
}
