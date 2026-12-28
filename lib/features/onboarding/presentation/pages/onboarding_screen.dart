import 'package:cuan_track/core/constants/app_dimens.dart';
import 'package:cuan_track/core/theme/app_colors.dart';
import 'package:cuan_track/core/theme/app_motion.dart';
import 'package:cuan_track/core/theme/app_styles.dart';
import 'package:cuan_track/core/widgets/app_canvas_background.dart';
import 'package:cuan_track/core/widgets/cuan_flow_logo.dart';
import 'package:cuan_track/core/widgets/custom_button.dart';
import 'package:cuan_track/core/widgets/fintech_components.dart';
import 'package:cuan_track/features/onboarding/presentation/widgets/animations/scene_1_receipt_anim.dart';
import 'package:cuan_track/features/onboarding/presentation/widgets/animations/scene_2_budget_anim.dart';
import 'package:cuan_track/features/onboarding/presentation/widgets/animations/scene_3_rocket_anim.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../auth/presentation/pages/login_screen.dart';
import '../cubit/onboarding_cubit.dart';

class OnboardingModel {
  final Widget animationWidget;
  final String badgeLabel;
  final String title;
  final String subtitle;
  final String btnText;

  OnboardingModel({
    required this.animationWidget,
    required this.badgeLabel,
    required this.title,
    required this.subtitle,
    required this.btnText,
  });
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late PageController _pageController;
  late final List<OnboardingModel> _pages;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);

    _pages = [
      OnboardingModel(
        animationWidget: const Scene1ReceiptAnim(),
        badgeLabel: 'Pencatatan Cerdas',
        title: 'Catat setiap transaksi',
        subtitle:
            'Pantau pemasukan dan pengeluaran harian dalam satu buku kas yang rapi',
        btnText: 'Lanjut',
      ),
      OnboardingModel(
        animationWidget: const Scene2BudgetAnim(),
        badgeLabel: 'Kontrol Anggaran',
        title: 'Tetapkan batas anggaran',
        subtitle:
            'Atur batas pengeluaran bulanan per kategori dan pantau realisasinya secara langsung',
        btnText: 'Lanjut',
      ),
      OnboardingModel(
        animationWidget: const Scene3RocketAnim(),
        badgeLabel: 'Target & Privasi',
        title: 'Pantau tabungan dan hutang',
        subtitle:
            'Catat target tabungan, cicilan, serta piutang dalam format yang jelas dan terenkripsi',
        btnText: 'Mulai',
      ),
    ];
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToNextPage(int currentIndex) {
    if (currentIndex < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    } else {
      _finishOnboarding();
    }
  }

  Future<void> _finishOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hasSeenOnboarding', true);

    if (mounted) {
      Navigator.pushReplacement(context, AppMotion.route(const LoginScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isLight = AppColors.isLight;
    SystemChrome.setSystemUIOverlayStyle(
      (isLight ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light)
          .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: AppColors.background,
          ),
    );

    return BlocProvider(
      create: (context) => OnboardingCubit(),
      child: BlocBuilder<OnboardingCubit, int>(
        builder: (context, currentIndex) {
          return AppCanvasBackground(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Stack(
                children: [
                  Positioned(
                    top: -80,
                    left: 0,
                    right: 0,
                    height: 360,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: AppColors.ambientEmeraldGlow,
                      ),
                    ),
                  ),
                  SafeArea(
                    child: Column(
                      children: [
                        _buildHeader(currentIndex),
                        Expanded(
                          child: PageView.builder(
                            controller: _pageController,
                            onPageChanged: (index) {
                              context.read<OnboardingCubit>().pageChanged(
                                index,
                              );
                            },
                            itemCount: _pages.length,
                            itemBuilder: (context, index) {
                              return _buildPageContent(_pages[index]);
                            },
                          ),
                        ),
                        _buildFooter(context, currentIndex),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(int index) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.lg,
        vertical: AppDimens.md,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          CuanFlowBrandHeader(
            logoSize: 26,
            fontSize: 17,
            accentTextColor: AppColors.primary,
          ),
          if (index < _pages.length - 1)
            GestureDetector(
              onTap: _finishOnboarding,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.s12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                  border: Border.all(color: AppColors.hairline),
                ),
                child: Text(
                  'Lewati',
                  style: AppStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            )
          else
            const SizedBox(height: 28),
        ],
      ),
    );
  }

  Widget _buildPageContent(OnboardingModel page) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppDimens.lg),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: AppDimens.md),
          FintechCard(
            gradient: AppColors.cardTonalGradient,
            borderColor: AppColors.hairlineStrong,
            radius: AppDimens.radiusHero,
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimens.md,
              vertical: AppDimens.lg,
            ),
            child: Center(child: page.animationWidget),
          ),
          const SizedBox(height: AppDimens.lg),
          FintechStatusBadge(label: page.badgeLabel, color: AppColors.primary),
          const SizedBox(height: AppDimens.s12),
          Text(
            page.title,
            textAlign: TextAlign.center,
            style: AppStyles.heading1.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppDimens.s12),
          Text(
            page.subtitle,
            textAlign: TextAlign.center,
            style: AppStyles.bodyTextSecondary.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context, int index) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimens.lg,
        AppDimens.sm,
        AppDimens.lg,
        AppDimens.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              _pages.length,
              (dotIndex) => AnimatedContainer(
                duration: AppDimens.durationEnter,
                curve: AppDimens.motionCurve,
                margin: const EdgeInsets.symmetric(horizontal: AppDimens.xs),
                height: 6,
                width: index == dotIndex ? 24 : 6,
                decoration: BoxDecoration(
                  color: index == dotIndex
                      ? AppColors.primary
                      : AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppDimens.lg),
          CustomButton(
            text: _pages[index].btnText,
            usePill: true,
            gradient: AppColors.primaryButtonGradient,
            height: AppDimens.buttonHeightL,
            onPressed: () => _goToNextPage(index),
          ),
          const SizedBox(height: AppDimens.xs),
        ],
      ),
    );
  }
}
