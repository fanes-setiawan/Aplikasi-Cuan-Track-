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
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../main/presentation/pages/main_screen.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';

class RegisterScreen extends StatefulWidget {
  final Widget? authenticatedDestinationOverride;

  const RegisterScreen({super.key, this.authenticatedDestinationOverride});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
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
            icon: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.hairline),
              ),
              child: Icon(
                Icons.chevron_left_rounded,
                size: 22,
                color: AppColors.textPrimary,
              ),
            ),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: BlocConsumer<AuthBloc, AuthState>(
          listener: (context, state) {
            if (state is Authenticated) {
              AppHelpers.showSnackBar(context, 'Akun berhasil dibuat');
              Navigator.pushAndRemoveUntil(
                context,
                AppMotion.route(
                  widget.authenticatedDestinationOverride ?? const MainScreen(),
                ),
                (route) => false,
              );
            } else if (state is AuthError) {
              AppHelpers.showSnackBar(context, state.message, isError: true);
            }
          },
          builder: (context, state) {
            final isLoading = state is AuthLoading;

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppDimens.lg,
                  AppDimens.sm,
                  AppDimens.lg,
                  AppDimens.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Buat akun baru',
                      style: AppStyles.heading1.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppDimens.xs),
                    Text(
                      'Mulai catat arus kas dan anggaran pribadi Anda',
                      style: AppStyles.bodyTextSecondary,
                    ),
                    const SizedBox(height: AppDimens.lg),

                    if (state is AuthError) ...[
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
                            label: 'Nama lengkap',
                            hintText: 'Nama lengkap',
                            prefixIcon: Icons.person_outline,
                            controller: _nameController,
                            fillColor: AppColors.surfaceElevated,
                          ),
                          const SizedBox(height: AppDimens.md),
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
                          const SizedBox(height: AppDimens.md),
                          CustomTextField(
                            label: 'Konfirmasi password',
                            hintText: '••••••••',
                            prefixIcon: Icons.lock_outline,
                            isPassword: true,
                            controller: _confirmPasswordController,
                            fillColor: AppColors.surfaceElevated,
                          ),
                          const SizedBox(height: AppDimens.lg),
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
                                  text: 'Daftar',
                                  usePill: true,
                                  gradient: AppColors.primaryButtonGradient,
                                  height: AppDimens.buttonHeightL,
                                  onPressed: () {
                                    final email = _emailController.text.trim();
                                    final password = _passwordController.text;
                                    final confirmPassword =
                                        _confirmPasswordController.text;

                                    if (email.isEmpty ||
                                        password.isEmpty ||
                                        confirmPassword.isEmpty) {
                                      AppHelpers.showSnackBar(
                                        context,
                                        'Semua field harus diisi',
                                        isError: true,
                                      );
                                      return;
                                    }

                                    if (password != confirmPassword) {
                                      AppHelpers.showSnackBar(
                                        context,
                                        'Password tidak cocok',
                                        isError: true,
                                      );
                                      return;
                                    }

                                    context.read<AuthBloc>().add(
                                      RegisterEvent(email, password),
                                    );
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
                            'Atau daftar dengan',
                            style: AppStyles.caption,
                          ),
                        ),
                        Expanded(child: Divider(color: AppColors.hairline)),
                      ],
                    ),
                    const SizedBox(height: AppDimens.lg),

                    CustomButton(
                      text: 'Daftar dengan Google',
                      usePill: true,
                      height: AppDimens.buttonHeightL,
                      backgroundColor: AppColors.surfaceCard,
                      onPressed: () {
                        context.read<AuthBloc>().add(LoginWithGoogleEvent());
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
                          'Sudah punya akun? ',
                          style: AppStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            Navigator.pop(context);
                          },
                          child: Text(
                            'Masuk',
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
            );
          },
        ),
      ),
    );
  }
}
