import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../core/widgets/fintech_components.dart';

/// Holds OAuth identity & token payload retrieved from Google Sign-In
/// for Firebase re-authentication. Never log token values.
class GoogleReauthPayload {
  final String email;
  final String? idToken;
  final String? accessToken;

  const GoogleReauthPayload({
    required this.email,
    this.idToken,
    this.accessToken,
  });
}

/// Re-authenticates the active Firebase user before allowing PIN recovery.
///
/// Returns `true` ONLY when Firebase re-authentication succeeds.
/// Cancellation or failure returns `false` and keeps the app locked.
class PinRecoverySheet extends StatefulWidget {
  final String? emailOverride;
  final bool? hasPasswordProviderOverride;
  final bool? hasGoogleProviderOverride;
  final Future<String?> Function(String password)?
  reauthenticateWithPasswordOverride;
  final Future<String?> Function()? reauthenticateWithGoogleOverride;
  final Future<GoogleReauthPayload?> Function()? googleTokenFetcherOverride;
  final Future<void> Function(GoogleReauthPayload payload)?
  googleCredentialReauthOverride;

  const PinRecoverySheet({
    super.key,
    this.emailOverride,
    this.hasPasswordProviderOverride,
    this.hasGoogleProviderOverride,
    this.reauthenticateWithPasswordOverride,
    this.reauthenticateWithGoogleOverride,
    this.googleTokenFetcherOverride,
    this.googleCredentialReauthOverride,
  });

  static Future<bool> show(
    BuildContext context, {
    String? emailOverride,
    bool? hasPasswordProviderOverride,
    bool? hasGoogleProviderOverride,
    Future<String?> Function(String password)?
    reauthenticateWithPasswordOverride,
    Future<String?> Function()? reauthenticateWithGoogleOverride,
    Future<GoogleReauthPayload?> Function()? googleTokenFetcherOverride,
    Future<void> Function(GoogleReauthPayload payload)?
    googleCredentialReauthOverride,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimens.radiusXL),
        ),
      ),
      builder: (_) => PinRecoverySheet(
        emailOverride: emailOverride,
        hasPasswordProviderOverride: hasPasswordProviderOverride,
        hasGoogleProviderOverride: hasGoogleProviderOverride,
        reauthenticateWithPasswordOverride: reauthenticateWithPasswordOverride,
        reauthenticateWithGoogleOverride: reauthenticateWithGoogleOverride,
        googleTokenFetcherOverride: googleTokenFetcherOverride,
        googleCredentialReauthOverride: googleCredentialReauthOverride,
      ),
    );
    return result == true;
  }

  @override
  State<PinRecoverySheet> createState() => _PinRecoverySheetState();
}

class _PinRecoverySheetState extends State<PinRecoverySheet> {
  final TextEditingController _passwordController = TextEditingController();
  bool _isVerifying = false;
  String? _errorMessage;

  bool get _hasTestOverride =>
      widget.emailOverride != null ||
      widget.hasPasswordProviderOverride != null ||
      widget.hasGoogleProviderOverride != null ||
      widget.reauthenticateWithPasswordOverride != null ||
      widget.reauthenticateWithGoogleOverride != null ||
      widget.googleTokenFetcherOverride != null ||
      widget.googleCredentialReauthOverride != null;

  User? get _currentUser =>
      _hasTestOverride ? null : FirebaseAuth.instance.currentUser;

  String get _email => widget.emailOverride ?? _currentUser?.email ?? '';

  bool get _hasPasswordProvider {
    if (widget.hasPasswordProviderOverride != null) {
      return widget.hasPasswordProviderOverride!;
    }
    final providers = _currentUser?.providerData ?? const [];
    return providers.any((p) => p.providerId == 'password');
  }

  bool get _hasGoogleProvider {
    if (widget.hasGoogleProviderOverride != null) {
      return widget.hasGoogleProviderOverride!;
    }
    final providers = _currentUser?.providerData ?? const [];
    return providers.any((p) => p.providerId == 'google.com');
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _verifyWithPassword() async {
    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _errorMessage = 'Password tidak boleh kosong.');
      return;
    }

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    try {
      String? err;
      if (widget.reauthenticateWithPasswordOverride != null) {
        err = await widget.reauthenticateWithPasswordOverride!(password);
      } else {
        final user = FirebaseAuth.instance.currentUser;
        final email = user?.email;
        if (user == null || email == null || email.isEmpty) {
          err = 'Sesi akun tidak ditemukan. Silakan masuk ulang.';
        } else {
          final cred = EmailAuthProvider.credential(
            email: email,
            password: password,
          );
          await user.reauthenticateWithCredential(cred);
        }
      }

      if (!mounted) return;
      if (err == null) {
        Navigator.pop(context, true);
      } else {
        setState(() => _errorMessage = err);
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
          _errorMessage = 'Password akun tidak sesuai.';
        } else if (e.code == 'too-many-requests') {
          _errorMessage = 'Terlalu banyak percobaan. Coba beberapa saat lagi.';
        } else {
          _errorMessage = 'Verifikasi identitas gagal. Silakan coba lagi.';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMessage = 'Verifikasi identitas gagal. Silakan coba lagi.',
      );
    } finally {
      if (mounted) {
        setState(() => _isVerifying = false);
      }
    }
  }

  Future<void> _verifyWithGoogle() async {
    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    try {
      String? err;
      if (widget.reauthenticateWithGoogleOverride != null) {
        err = await widget.reauthenticateWithGoogleOverride!();
      } else {
        final User? activeUser = widget.googleCredentialReauthOverride != null
            ? null
            : FirebaseAuth.instance.currentUser;
        if (widget.googleCredentialReauthOverride == null &&
            activeUser == null) {
          err = 'Sesi akun tidak ditemukan. Silakan masuk ulang.';
        } else {
          final GoogleReauthPayload? payload;
          if (widget.googleTokenFetcherOverride != null) {
            payload = await widget.googleTokenFetcherOverride!();
          } else {
            // google_sign_in 6.3.0: signOut() clears ONLY the local GoogleSignIn
            // cache so the user must actively re-select/confirm their Google
            // account and obtain fresh OAuth tokens without signing out FirebaseAuth.
            final googleSignIn = GoogleSignIn();
            try {
              await googleSignIn.signOut();
            } catch (_) {}
            final googleUser = await googleSignIn.signIn();
            if (googleUser == null) {
              payload = null;
            } else {
              final googleAuth = await googleUser.authentication;
              payload = GoogleReauthPayload(
                email: googleUser.email,
                idToken: googleAuth.idToken,
                accessToken: googleAuth.accessToken,
              );
            }
          }

          final activeEmail = widget.emailOverride ?? activeUser?.email;
          if (payload == null) {
            err = 'Verifikasi Google dibatalkan.';
          } else if (activeEmail != null &&
              activeEmail.isNotEmpty &&
              payload.email.toLowerCase() != activeEmail.toLowerCase()) {
            err = 'Akun Google tidak cocok dengan akun yang sedang aktif.';
          } else if ((payload.idToken == null || payload.idToken!.isEmpty) &&
              (payload.accessToken == null || payload.accessToken!.isEmpty)) {
            err = 'Token autentikasi Google tidak tersedia. Silakan coba lagi.';
          } else if (widget.googleCredentialReauthOverride != null) {
            await widget.googleCredentialReauthOverride!(payload);
          } else {
            final cred = GoogleAuthProvider.credential(
              accessToken: payload.accessToken,
              idToken: payload.idToken,
            );
            await activeUser!.reauthenticateWithCredential(cred);
          }
        }
      }

      if (!mounted) return;
      if (err == null) {
        Navigator.pop(context, true);
      } else {
        setState(() => _errorMessage = err);
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.code == 'user-mismatch') {
          _errorMessage =
              'Akun Google tidak cocok dengan akun yang sedang aktif.';
        } else if (e.code == 'invalid-credential') {
          _errorMessage =
              'Kredensial Google tidak valid atau kedaluwarsa. Silakan coba lagi.';
        } else if (e.code == 'network-request-failed') {
          _errorMessage = 'Koneksi internet bermasalah. Periksa jaringan Anda.';
        } else if (e.code == 'too-many-requests') {
          _errorMessage = 'Terlalu banyak percobaan. Coba beberapa saat lagi.';
        } else {
          _errorMessage = 'Verifikasi Google gagal. Silakan coba lagi.';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMessage = 'Verifikasi Google gagal. Silakan coba lagi.',
      );
    } finally {
      if (mounted) {
        setState(() => _isVerifying = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPassword = _hasPasswordProvider;
    final canGoogle = _hasGoogleProvider;

    return Padding(
      padding: EdgeInsets.only(
        left: AppDimens.lg,
        right: AppDimens.lg,
        top: AppDimens.md,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppDimens.lg,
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
                FintechIconBadge(
                  icon: Icons.verified_user_outlined,
                  color: AppColors.primary,
                  size: 40,
                  iconSize: 20,
                ),
                const SizedBox(width: AppDimens.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Pemulihan PIN', style: AppStyles.heading3),
                      const SizedBox(height: 2),
                      Text(
                        'Verifikasi ulang identitas akun Anda',
                        style: AppStyles.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimens.md),
            if (_email.isNotEmpty) ...[
              FintechCard(
                color: AppColors.surfaceElevated,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.md,
                  vertical: AppDimens.s12,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.account_circle_outlined,
                      color: AppColors.primary,
                      size: 18,
                    ),
                    const SizedBox(width: AppDimens.sm),
                    Expanded(
                      child: Text(
                        _email,
                        style: AppStyles.bodyMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDimens.md),
            ],
            if (_errorMessage != null) ...[
              FintechCard(
                color: AppColors.negativeTint,
                borderColor: AppColors.negative.withValues(alpha: 0.35),
                padding: const EdgeInsets.all(AppDimens.s12),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.negative,
                      size: 18,
                    ),
                    const SizedBox(width: AppDimens.sm),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: AppStyles.caption.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDimens.md),
            ],
            if (canPassword) ...[
              CustomTextField(
                label: 'Password Akun',
                hintText: 'Masukkan password akun Anda',
                prefixIcon: Icons.lock_outline_rounded,
                isPassword: true,
                controller: _passwordController,
                fillColor: AppColors.surfaceElevated,
              ),
              const SizedBox(height: AppDimens.md),
              _isVerifying
                  ? Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: AppDimens.s12),
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                    )
                  : CustomButton(
                      text: 'Verifikasi Identitas',
                      usePill: true,
                      gradient: AppColors.primaryButtonGradient,
                      onPressed: _verifyWithPassword,
                    ),
            ],
            if (canPassword && canGoogle) const SizedBox(height: AppDimens.s12),
            if (canGoogle)
              _isVerifying && !canPassword
                  ? Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: AppDimens.s12),
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                    )
                  : CustomButton(
                      text: 'Verifikasi Google',
                      usePill: true,
                      isOutlined: canPassword,
                      gradient: canPassword
                          ? null
                          : AppColors.primaryButtonGradient,
                      onPressed: _isVerifying ? () {} : _verifyWithGoogle,
                    ),
            if (!canPassword && !canGoogle) ...[
              FintechCard(
                color: AppColors.warningTint,
                borderColor: AppColors.warning.withValues(alpha: 0.35),
                padding: const EdgeInsets.all(AppDimens.md),
                child: Text(
                  'Metode autentikasi ulang tidak tersedia pada sesi ini. Silakan keluar dan masuk ulang dengan akun Anda.',
                  style: AppStyles.caption.copyWith(
                    color: AppColors.textPrimary,
                    height: 1.4,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppDimens.sm),
            TextButton(
              onPressed: _isVerifying
                  ? null
                  : () => Navigator.pop(context, false),
              child: Text(
                'Batal',
                style: AppStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
