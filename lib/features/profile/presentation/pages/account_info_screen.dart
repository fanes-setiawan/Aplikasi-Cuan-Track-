import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/services/encryption_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';
import '../../../auth/presentation/bloc/auth_state.dart';

typedef AccountProfileSaveHandler =
    Future<void> Function({
      required String name,
      required String username,
      required String phone,
    });

class AccountInfoScreen extends StatefulWidget {
  final String? initialName;
  final String? initialEmail;
  final String? initialPhone;
  final String? photoUrlOverride;
  final bool? isGoogleLinkedOverride;
  final AccountProfileSaveHandler? onSaveOverride;

  const AccountInfoScreen({
    super.key,
    this.initialName,
    this.initialEmail,
    this.initialPhone,
    this.photoUrlOverride,
    this.isGoogleLinkedOverride,
    this.onSaveOverride,
  });

  @override
  State<AccountInfoScreen> createState() => _AccountInfoScreenState();
}

class _AccountInfoScreenState extends State<AccountInfoScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final String? _photoUrl;
  late final bool _isGoogleLinked;
  late final bool _isLoggedIn;
  bool _isSaving = false;

  bool get _hasOverride =>
      widget.initialName != null ||
      widget.initialEmail != null ||
      widget.initialPhone != null ||
      widget.photoUrlOverride != null ||
      widget.isGoogleLinkedOverride != null ||
      widget.onSaveOverride != null;

  @override
  void initState() {
    super.initState();
    final User? user = _hasOverride ? null : FirebaseAuth.instance.currentUser;
    final String email = widget.initialEmail ?? user?.email ?? '';
    final String name =
        widget.initialName ??
        user?.displayName ??
        (email.contains('@') ? email.split('@')[0] : 'Pengguna');
    _photoUrl = widget.photoUrlOverride ?? user?.photoURL;
    _isLoggedIn = _hasOverride ? email.isNotEmpty : user != null;
    _isGoogleLinked =
        widget.isGoogleLinkedOverride ??
        (user?.providerData.any((p) => p.providerId == 'google.com') ?? false);

    _nameController = TextEditingController(text: name);
    _usernameController = TextEditingController(
      text: email.contains('@') ? email.split('@')[0] : '',
    );
    _emailController = TextEditingController(text: email);
    _phoneController = TextEditingController(
      text: widget.initialPhone ?? user?.phoneNumber ?? '',
    );

    if (!_hasOverride && user != null) {
      _loadSavedFirestoreProfile(user.uid);
    }
  }

  Future<void> _loadSavedFirestoreProfile(String uid) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      if (!mounted || !doc.exists) return;
      final data = doc.data();
      if (data == null) return;
      final enc = EncryptionService.instance;
      final savedName = enc.decryptString(data['name'])?.trim();
      final savedUsername = enc.decryptString(data['username'])?.trim();
      final savedPhone = enc.decryptString(data['phone'])?.trim();
      setState(() {
        if (savedName != null && savedName.isNotEmpty) {
          _nameController.text = savedName;
        }
        if (savedUsername != null && savedUsername.isNotEmpty) {
          _usernameController.text = savedUsername;
        }
        if (savedPhone != null && savedPhone.isNotEmpty) {
          _phoneController.text = savedPhone;
        }
      });
    } catch (_) {
      // Keep Firebase Auth values when offline or unavailable.
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  AuthBloc? _maybeAuthBloc(BuildContext context) {
    try {
      return BlocProvider.of<AuthBloc>(context, listen: false);
    } catch (_) {
      return null;
    }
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

  Future<void> _handleSave() async {
    if (_isSaving) return;

    final trimmedName = _nameController.text.trim();
    final trimmedUsername = _usernameController.text.trim();
    final trimmedPhone = _phoneController.text.trim();

    if (trimmedName.length < 2) {
      AppHelpers.showSnackBar(
        context,
        'Nama lengkap minimal 2 karakter',
        isError: true,
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      if (widget.onSaveOverride != null) {
        await widget.onSaveOverride!(
          name: trimmedName,
          username: trimmedUsername,
          phone: trimmedPhone,
        );
      } else if (!_hasOverride) {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) {
          throw Exception('Sesi akun tidak ditemukan. Silakan masuk ulang.');
        }
        await user.updateDisplayName(trimmedName);
        await user.reload();

        // Merge only non-financial profile metadata; never touch isPremium or
        // encrypted financial subcollections.
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'name': trimmedName,
          'username': trimmedUsername,
          'phone': trimmedPhone,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      if (!mounted) return;
      Navigator.pop(context, true);
      AppHelpers.showSnackBar(context, 'Profil berhasil diperbarui');
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AppHelpers.showSnackBar(
        context,
        'Gagal menyimpan profil. Periksa koneksi internet Anda.',
        isError: true,
      );
    }
  }

  void _showDeleteAccountDialog(BuildContext context, AuthBloc authBloc) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimens.radiusL),
          side: BorderSide(color: AppColors.negative.withValues(alpha: 0.35)),
        ),
        title: Row(
          children: [
            FintechIconBadge(
              icon: Icons.warning_amber_rounded,
              color: AppColors.negative,
              size: 38,
              iconSize: 20,
            ),
            const SizedBox(width: AppDimens.s12),
            Expanded(
              child: Text(
                'Hapus Akun',
                style: AppStyles.heading3.copyWith(color: AppColors.negative),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tindakan ini tidak dapat dibatalkan!',
              style: AppStyles.bodyMedium,
            ),
            const SizedBox(height: AppDimens.s12),
            Text(
              'Semua data berikut akan dihapus secara permanen:',
              style: AppStyles.bodyTextSecondary.copyWith(fontSize: 13),
            ),
            const SizedBox(height: AppDimens.sm),
            ...[
              '• Semua transaksi',
              '• Anggaran (budget)',
              '• Kategori kustom',
              '• Metode pembayaran',
              '• Tabungan & hutang',
              '• Akun Firebase Auth',
            ].map(
              (item) => Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(item, style: AppStyles.caption),
              ),
            ),
          ],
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
              authBloc.add(DeleteAccountEvent());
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
              'Ya, Hapus Akun',
              style: AppStyles.bodyMedium.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppColors.isLight ? 0.10 : 0.16),
        borderRadius: BorderRadius.circular(AppDimens.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppStyles.caption.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountActionRow({
    required IconData icon,
    required Color accentColor,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    Color? titleColor,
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
                color: accentColor,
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
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: AppDimens.sm),
                trailing,
              ] else if (onTap != null) ...[
                const SizedBox(width: AppDimens.sm),
                Icon(
                  Icons.chevron_right_rounded,
                  color:
                      titleColor?.withValues(alpha: 0.7) ?? AppColors.textMuted,
                  size: AppDimens.iconM,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final authBloc = _maybeAuthBloc(context);
    final displayName = _nameController.text.trim().isEmpty
        ? 'Pengguna'
        : _nameController.text.trim();
    final initials = _extractInitials(displayName);

    Widget body = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppDimens.screenHorizontal,
        AppDimens.sm,
        AppDimens.screenHorizontal,
        AppDimens.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(AppDimens.s20),
            decoration: BoxDecoration(
              color: AppColors.surfaceSection,
              borderRadius: BorderRadius.circular(AppDimens.radiusXL),
            ),
            child: Column(
              children: [
                Container(
                  width: 84,
                  height: 84,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.emeraldBorder,
                      width: 2,
                    ),
                  ),
                  child: _photoUrl != null
                      ? CircleAvatar(
                          backgroundColor: AppColors.surfaceElevated,
                          backgroundImage: NetworkImage(_photoUrl),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: AppColors.primaryButtonGradient,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            initials,
                            style: AppStyles.heading1.copyWith(
                              color: AppColors.onPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: AppDimens.s12),
                Text(
                  displayName,
                  style: AppStyles.heading2.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (_emailController.text.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    _emailController.text,
                    style: AppStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
                if (_isLoggedIn) ...[
                  const SizedBox(height: AppDimens.s12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: AppDimens.sm,
                    runSpacing: AppDimens.xs,
                    children: [
                      _buildStatusChip(
                        icon: Icons.verified_user_outlined,
                        label: 'Enkripsi AES-256 aktif',
                        color: AppColors.primary,
                      ),
                      _buildStatusChip(
                        icon: _isGoogleLinked
                            ? Icons.g_mobiledata_rounded
                            : Icons.mail_outline_rounded,
                        label: _isGoogleLinked
                            ? 'Terhubung Google'
                            : 'Akun Email',
                        color: AppColors.info,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppDimens.lg),
          const FintechSectionHeader(title: 'Data Profil'),
          const SizedBox(height: AppDimens.s12),
          Container(
            padding: const EdgeInsets.all(AppDimens.md),
            decoration: BoxDecoration(
              color: AppColors.surfaceSection,
              borderRadius: BorderRadius.circular(AppDimens.radiusXL),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CustomTextField(
                  label: 'NAMA LENGKAP',
                  hintText: 'Masukkan nama lengkap Anda',
                  controller: _nameController,
                  onChanged: (_) => setState(() {}),
                  prefixIcon: Icons.person_outline_rounded,
                  fillColor: AppColors.surfaceCard,
                  textColor: AppColors.textPrimary,
                  labelColor: AppColors.textSecondary,
                  borderColor: AppColors.hairline,
                ),
                const SizedBox(height: AppDimens.md),
                CustomTextField(
                  label: 'NAMA PANGGILAN / USERNAME',
                  hintText: 'username_anda',
                  controller: _usernameController,
                  prefixIcon: Icons.alternate_email_rounded,
                  fillColor: AppColors.surfaceCard,
                  textColor: AppColors.textPrimary,
                  labelColor: AppColors.textSecondary,
                  borderColor: AppColors.hairline,
                ),
                const SizedBox(height: AppDimens.md),
                CustomTextField(
                  label: 'EMAIL',
                  hintText: 'user.email@example.com',
                  controller: _emailController,
                  readOnly: true,
                  helperText: 'Email terhubung dengan akun masuk Anda',
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  fillColor: AppColors.surfaceElevated,
                  textColor: AppColors.textSecondary,
                  labelColor: AppColors.textSecondary,
                  borderColor: AppColors.hairline,
                ),
                const SizedBox(height: AppDimens.md),
                CustomTextField(
                  label: 'NOMOR TELEPON',
                  hintText: '+62 812 3456 7890',
                  controller: _phoneController,
                  prefixIcon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  fillColor: AppColors.surfaceCard,
                  textColor: AppColors.textPrimary,
                  labelColor: AppColors.textSecondary,
                  borderColor: AppColors.hairline,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimens.lg),
          _isSaving
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppDimens.s12,
                    ),
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                )
              : CustomButton(
                  text: 'Simpan Perubahan',
                  usePill: true,
                  gradient: AppColors.primaryButtonGradient,
                  onPressed: _handleSave,
                ),
          if (authBloc != null) ...[
            const SizedBox(height: AppDimens.xl),
            const FintechSectionHeader(title: 'Koneksi Akun'),
            const SizedBox(height: AppDimens.s12),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceSection,
                borderRadius: BorderRadius.circular(AppDimens.radiusXL),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppDimens.radiusXL),
                child: _isGoogleLinked
                    ? _buildAccountActionRow(
                        icon: Icons.verified_rounded,
                        accentColor: AppColors.positive,
                        title: 'Akun Google Terhubung',
                        subtitle: 'Masuk cepat dengan akun Google sudah aktif',
                        trailing: FintechStatusBadge(
                          label: 'Aktif',
                          color: AppColors.positive,
                        ),
                      )
                    : _buildAccountActionRow(
                        icon: Icons.link_rounded,
                        accentColor: AppColors.info,
                        title: 'Tautkan Akun Google',
                        subtitle: 'Hubungkan akun Google untuk akses cepat',
                        onTap: () => authBloc.add(LinkGoogleAccountEvent()),
                      ),
              ),
            ),
            const SizedBox(height: AppDimens.lg),
            const FintechSectionHeader(title: 'Zona Berbahaya'),
            const SizedBox(height: AppDimens.s12),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceSection,
                borderRadius: BorderRadius.circular(AppDimens.radiusXL),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppDimens.radiusXL),
                child: _buildAccountActionRow(
                  icon: Icons.delete_forever_outlined,
                  accentColor: AppColors.negative,
                  title: 'Hapus Akun',
                  subtitle: 'Hapus akun beserta seluruh data secara permanen',
                  titleColor: AppColors.negative,
                  onTap: () => _showDeleteAccountDialog(context, authBloc),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (authBloc != null) {
      body = BlocListener<AuthBloc, AuthState>(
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
        child: body,
      );
    }

    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textPrimary,
              size: AppDimens.iconM,
            ),
          ),
          centerTitle: true,
          title: Text('Detail Informasi Akun', style: AppStyles.heading3),
        ),
        body: body,
      ),
    );
  }
}
