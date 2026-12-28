import 'package:cuan_track/features/main/presentation/pages/main_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/cuan_flow_logo.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  final Widget? authenticatedDestinationOverride;

  const LoginScreen({super.key, this.authenticatedDestinationOverride});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showForgotPasswordDialog(BuildContext context) {
    final resetEmailController = TextEditingController(
      text: _emailController.text.trim(),
    );
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusL),
            side: BorderSide(color: AppColors.hairlineStrong),
          ),
          title: Row(
            children: [
              FintechIconBadge(
                icon: Icons.lock_reset_rounded,
                color: AppColors.primary,
                size: 36,
                iconSize: 18,
              ),
              const SizedBox(width: AppDimens.s12),
              Expanded(
                child: Text('Reset Password', style: AppStyles.heading3),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Masukkan email Anda untuk menerima link reset password.',
                style: AppStyles.bodyTextSecondary.copyWith(fontSize: 13.5),
              ),
              const SizedBox(height: AppDimens.md),
              CustomTextField(
                label: 'Email',
                hintText: 'nama@email.com',
                prefixIcon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                controller: resetEmailController,
                fillColor: AppColors.surfaceElevated,
                textColor: AppColors.textPrimary,
                labelColor: AppColors.textSecondary,
                hintColor: AppColors.textMuted,
                borderColor: AppColors.hairline,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                'Batal',
                style: AppStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                final email = resetEmailController.text.trim();
                if (email.isNotEmpty) {
                  Navigator.pop(dialogContext);
                  context.read<AuthBloc>().add(ForgotPasswordEvent(email));
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppDimens.radiusM),
                ),
              ),
              child: Text(
                'Kirim',
                style: AppStyles.bodyMedium.copyWith(
                  color: AppColors.onPrimary,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: BlocConsumer<AuthBloc, AuthState>(
          listener: (context, state) {
            if (state is Authenticated) {
              AppHelpers.showSnackBar(context, 'Berhasil masuk');
              Navigator.pushAndRemoveUntil(
                context,
                AppMotion.route(
                  widget.authenticatedDestinationOverride ?? const MainScreen(),
                ),
                (route) => false,
              );
            } else if (state is AuthError) {
              AppHelpers.showSnackBar(context, state.message, isError: true);
            } else if (state is AuthActionSuccess) {
              AppHelpers.showSnackBar(context, state.message);
            }
          },
          builder: (context, state) {
            final isLoading = state is AuthLoading;

            return Stack(
              children: [
                Positioned(
                  top: -100,
                  left: 0,
                  right: 0,
                  height: 320,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: AppColors.ambientEmeraldGlow,
                    ),
                  ),
                ),
                SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppDimens.lg,
                      AppDimens.lg,
                      AppDimens.lg,
                      AppDimens.xl,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: AppDimens.sm),
                        CuanFlowBrandHeader(
                          logoSize: 34,
                          fontSize: 20,
                          accentTextColor: AppColors.primary,
                        ),
                        const SizedBox(height: AppDimens.lg),
                        Text(
                          'Masuk ke Cuan Track',
                          style: AppStyles.heading1.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppDimens.xs),
                        Text(
                          'Lanjutkan pencatatan arus kas dan anggaran Anda',
                          style: AppStyles.bodyTextSecondary,
                        ),
                        const SizedBox(height: AppDimens.lg),

                        if (state is AuthError) ...[
                          FintechCard(
                            color: AppColors.negativeTint,
                            borderColor: AppColors.negative.withValues(
                              alpha: 0.35,
                            ),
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
                                    state.message,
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

                        FintechCard(
                          padding: const EdgeInsets.all(AppDimens.s20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              CustomTextField(
                                label: 'Email',
                                hintText: 'nama@email.com',
                                prefixIcon: Icons.email_outlined,
                                keyboardType: TextInputType.emailAddress,
                                controller: _emailController,
                                fillColor: AppColors.surfaceElevated,
                              ),
                              const SizedBox(height: AppDimens.md),
                              CustomTextField(
                                label: 'Password',
                                hintText: '••••••••',
                                prefixIcon: Icons.lock_outline,
                                isPassword: true,
                                controller: _passwordController,
                                fillColor: AppColors.surfaceElevated,
                              ),
                              const SizedBox(height: AppDimens.xs),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () =>
                                      _showForgotPasswordDialog(context),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppDimens.xs,
                                      vertical: AppDimens.xs,
                                    ),
                                  ),
                                  child: Text(
                                    'Lupa Password?',
                                    style: AppStyles.caption.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppDimens.sm),
                              isLoading
                                  ? Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: AppDimens.s12,
                                      ),
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    )
                                  : CustomButton(
                                      text: 'Masuk',
                                      usePill: true,
                                      gradient: AppColors.primaryButtonGradient,
                                      height: AppDimens.buttonHeightL,
                                      onPressed: () {
                                        final email = _emailController.text
                                            .trim();
                                        final password =
                                            _passwordController.text;
                                        if (email.isNotEmpty &&
                                            password.isNotEmpty) {
                                          context.read<AuthBloc>().add(
                                            LoginEvent(email, password),
                                          );
                                        } else {
                                          AppHelpers.showSnackBar(
                                            context,
                                            'Email dan password tidak boleh kosong',
                                            isError: true,
                                          );
                                        }
                                      },
                                    ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppDimens.lg),

                        Row(
                          children: [
                            Expanded(child: Divider(color: AppColors.hairline)),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppDimens.md,
                              ),
                              child: Text(
                                'Atau masuk dengan',
                                style: AppStyles.caption,
                              ),
                            ),
                            Expanded(child: Divider(color: AppColors.hairline)),
                          ],
                        ),
                        const SizedBox(height: AppDimens.lg),

                        CustomButton(
                          text: 'Masuk dengan Google',
                          usePill: true,
                          height: AppDimens.buttonHeightL,
                          backgroundColor: AppColors.surfaceCard,
                          onPressed: () {
                            context.read<AuthBloc>().add(
                              LoginWithGoogleEvent(),
                            );
                          },
                          isOutlined: true,
                          icon: SvgPicture.asset(
                            AppAssets.iconGoogle,
                            width: 18,
                            height: 18,
                          ),
                        ),
                        const SizedBox(height: AppDimens.xl),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Belum punya akun? ',
                              style: AppStyles.caption.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  AppMotion.route(
                                    RegisterScreen(
                                      authenticatedDestinationOverride: widget
                                          .authenticatedDestinationOverride,
                                    ),
                                  ),
                                );
                              },
                              child: Text(
                                'Daftar',
                                style: AppStyles.caption.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
