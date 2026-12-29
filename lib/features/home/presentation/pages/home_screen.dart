// ignore_for_file: deprecated_member_use

import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showcaseview/showcaseview.dart';

import '../../../../core/bloc/privacy_cubit.dart';
import '../../../../core/constants/app_dimens.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../core/services/remote_config_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/assistant_avatar.dart';
import '../../../../core/widgets/app_shimmer.dart';
import '../../../../core/widgets/cuan_banner_ad_widget.dart';
import '../../../../core/widgets/cuan_flow_logo.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../../core/widgets/ledger_indicator.dart';
import '../../../../injection_container.dart';
import '../../../ai_chat/presentation/bloc/ai_chat_bloc.dart';
import '../../../ai_chat/presentation/pages/ai_chat_screen.dart';
import '../../../budget/presentation/bloc/budget_bloc.dart';
import '../../../budget/presentation/bloc/budget_event.dart';
import '../../../budget/presentation/bloc/budget_state.dart';
import '../../../debt/presentation/bloc/debt_bloc.dart';
import '../../../debt/presentation/bloc/debt_event.dart';
import '../../../debt/presentation/bloc/debt_state.dart';
import '../../../debt/presentation/pages/debt_screen.dart';
import '../../../history/presentation/pages/all_time_report_screen.dart';
import '../../../main/presentation/pages/main_screen.dart';
import '../../../notification/presentation/pages/notification_screen.dart';
import '../../../savings/domain/entities/savings_goal_entity.dart';
import '../../../savings/presentation/bloc/savings_bloc.dart';
import '../../../savings/presentation/bloc/savings_event.dart';
import '../../../savings/presentation/bloc/savings_state.dart';
import '../../../smart_capture/domain/services/temp_file_cleaner.dart';
import '../../../smart_capture/presentation/pages/receipt_camera_screen.dart';
import '../../../savings/presentation/pages/savings_screen.dart';
import '../../../transaction/presentation/pages/add_transaction_screen.dart';
import '../../../transaction/presentation/pages/transaction_detail_screen.dart';
import '../../../transaction/presentation/widgets/receipt_analysis_sheet.dart';
import '../../domain/entities/transaction_entity.dart';
import '../bloc/home_bloc.dart';
import '../bloc/home_event.dart';
import '../bloc/home_state.dart';
import 'expense_analysis_screen.dart';

class HomeScreen extends StatelessWidget {
  final bool? enableAiChatOverride;

  const HomeScreen({super.key, this.enableAiChatOverride});

  @override
  Widget build(BuildContext context) {
    return ShowCaseWidget(
      builder: (context) =>
          _HomeScreenContent(enableAiChatOverride: enableAiChatOverride),
    );
  }
}

class _HomeScreenContent extends StatefulWidget {
  final bool? enableAiChatOverride;

  const _HomeScreenContent({this.enableAiChatOverride});

  @override
  State<_HomeScreenContent> createState() => _HomeScreenContentState();
}

class _HomeScreenContentState extends State<_HomeScreenContent> {
  final GlobalKey _balanceKey = GlobalKey();
  final GlobalKey _addTrxKey = GlobalKey();
  final GlobalKey _scanKey = GlobalKey();
  String _userName = 'Akun';
  String _userId = '';

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _userId = user.uid;
      final rawName = user.displayName?.trim();
      _userName = (rawName != null && rawName.isNotEmpty)
          ? rawName
          : (user.email?.split('@').first ?? 'Akun');

      context.read<HomeBloc>().add(StartListeningTransactions(_userId));

      // Ensure dashboard secondary summaries are loaded once if still initial.
      if (context.read<SavingsBloc>().state is SavingsInitial) {
        context.read<SavingsBloc>().add(LoadSavingsGoals(_userId));
      }
      if (context.read<DebtBloc>().state is DebtInitial) {
        context.read<DebtBloc>().add(LoadDebts(_userId));
      }
      if (context.read<BudgetBloc>().state is BudgetInitial) {
        context.read<BudgetBloc>().add(LoadBudgets(_userId));
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final prefs = await SharedPreferences.getInstance();
      final bool hasShown = prefs.getBool('has_shown_home_showcase') ?? false;
      if (!hasShown && mounted) {
        ShowCaseWidget.of(
          context,
        ).startShowCase([_balanceKey, _addTrxKey, _scanKey]);
        await prefs.setBool('has_shown_home_showcase', true);
      }
    });
  }

  Future<void> _onRefresh() async {
    if (_userId.isEmpty) return;
    context.read<HomeBloc>().add(LoadHomeData(_userId));
    context.read<SavingsBloc>().add(LoadSavingsGoals(_userId));
    context.read<DebtBloc>().add(LoadDebts(_userId));
    context.read<BudgetBloc>().add(LoadBudgets(_userId));
  }

  Future<void> _openReceiptScanner() async {
    final path = await ReceiptCameraScreen.open(context);
    if (path != null && path.isNotEmpty && mounted) {
      try {
        await ReceiptAnalysisSheet.show(context, path);
      } finally {
        await TempFileCleaner.deleteIfManaged(path);
      }
    }
  }

  String _formatCurrency(double amount) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(amount);
  }

  String _currentPeriodLabel() {
    final formatted = DateFormat('MMMM yyyy', 'id_ID').format(DateTime.now());
    if (formatted.isEmpty) return formatted;
    return formatted[0].toUpperCase() + formatted.substring(1);
  }

  IconData _categoryIcon(String? categoryName, bool isIncome) {
    final name = (categoryName ?? '').toLowerCase();
    if (name.contains('gaji') || name.contains('salary')) {
      return Icons.payments_rounded;
    }
    if (name.contains('bonus')) return Icons.stars_rounded;
    if (name.contains('invest')) return Icons.trending_up_rounded;
    if (name.contains('makan') ||
        name.contains('minum') ||
        name.contains('kopi') ||
        name.contains('food')) {
      return Icons.restaurant_rounded;
    }
    if (name.contains('transport') ||
        name.contains('bensin') ||
        name.contains('ojek') ||
        name.contains('parkir')) {
      return Icons.directions_car_rounded;
    }
    if (name.contains('belanja') || name.contains('shop')) {
      return Icons.shopping_cart_rounded;
    }
    if (name.contains('internet') ||
        name.contains('wifi') ||
        name.contains('pulsa') ||
        name.contains('tagihan')) {
      return Icons.wifi_rounded;
    }
    if (name.contains('hiburan') || name.contains('nonton')) {
      return Icons.movie_outlined;
    }
    return isIncome ? Icons.south_west_rounded : Icons.north_east_rounded;
  }

  Color _categoryColor(String? categoryName, bool isIncome) {
    if (isIncome) return AppColors.positive;
    final name = (categoryName ?? '').toLowerCase();
    if (name.contains('belanja')) return AppColors.info;
    if (name.contains('makan') || name.contains('minum')) {
      return AppColors.negative;
    }
    if (name.contains('transport')) return AppColors.warning;
    if (name.contains('hiburan')) return AppColors.purple;
    if (name.contains('internet') || name.contains('tagihan')) {
      return const Color(0xFF06B6D4);
    }
    return AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: BlocBuilder<PrivacyCubit, bool>(
            builder: (context, isPrivacyEnabled) {
              return BlocBuilder<HomeBloc, HomeState>(
                builder: (context, state) {
                  if (state is HomeLoading || state is HomeInitial) {
                    return _buildHomeShimmer();
                  }

                  if (state is HomeError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppDimens.lg),
                        child: EmptyState(
                          title: 'Gagal memuat beranda',
                          subtitle: state.message,
                          actionLabel: 'Coba lagi',
                          onAction: _onRefresh,
                        ),
                      ),
                    );
                  }

                  final loaded = state is HomeLoaded
                      ? state
                      : const HomeLoaded(
                          totalBalance: 0,
                          monthlyIncome: 0,
                          monthlyExpenses: 0,
                          recentTransactions: [],
                          expenseChartData: {},
                        );

                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppDimens.screenHorizontal,
                          AppDimens.s12,
                          AppDimens.screenHorizontal,
                          AppDimens.xs,
                        ),
                        child: _buildTopBar(context),
                      ),
                      Expanded(
                        child: RefreshIndicator(
                          color: AppColors.primary,
                          backgroundColor: AppColors.surfaceCard,
                          onRefresh: _onRefresh,
                          child: AnimationLimiter(
                            child: SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(
                                AppDimens.screenHorizontal,
                                AppDimens.xs,
                                AppDimens.screenHorizontal,
                                AppDimens.xl,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: AnimationConfiguration.toStaggeredList(
                                  duration: AppDimens.durationEnter,
                                  childAnimationBuilder: (widget) =>
                                      SlideAnimation(
                                        verticalOffset: 10.0,
                                        curve: AppMotion.curveStandard,
                                        child: FadeInAnimation(
                                          curve: AppMotion.curveStandard,
                                          child: widget,
                                        ),
                                      ),
                                  children: [
                                    _buildGreetingBlock(),
                                    const SizedBox(height: AppDimens.md),
                                    Showcase(
                                      key: _balanceKey,
                                      description:
                                          'Saldo total keseluruhan serta tren perubahan dari bulan lalu',
                                      child: _buildHeroBalanceCard(
                                        loaded,
                                        isPrivacyEnabled: isPrivacyEnabled,
                                      ),
                                    ),
                                    const SizedBox(height: AppDimens.lg),
                                    _buildQuickActions(context),
                                    const SizedBox(height: AppDimens.lg),
                                    _buildMonthlySummary(
                                      context,
                                      loaded,
                                      isPrivacyEnabled: isPrivacyEnabled,
                                    ),
                                    const SizedBox(height: AppDimens.lg),
                                    const FintechHairlineDivider(),
                                    const SizedBox(height: AppDimens.lg),
                                    _buildFinancialGoalsSection(
                                      context,
                                      isPrivacyEnabled: isPrivacyEnabled,
                                    ),
                                    const SizedBox(height: AppDimens.lg),
                                    _buildBudgetAndDebtRow(
                                      context,
                                      isPrivacyEnabled: isPrivacyEnabled,
                                    ),
                                    if (loaded.expenseChartData.isNotEmpty) ...[
                                      const SizedBox(height: AppDimens.lg),
                                      const FintechHairlineDivider(),
                                      const SizedBox(height: AppDimens.lg),
                                      _buildExpenseAnalysis(
                                        loaded.expenseChartData,
                                      ),
                                    ],
                                    const SizedBox(height: AppDimens.lg),
                                    const FintechHairlineDivider(),
                                    const SizedBox(height: AppDimens.lg),
                                    if (loaded.recentTransactions.isEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: AppDimens.s12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.surfaceSection,
                                          borderRadius: BorderRadius.circular(
                                            AppDimens.radiusXL,
                                          ),
                                        ),
                                        child: EmptyState(
                                          title: 'Belum ada transaksi',
                                          subtitle:
                                              'Catat transaksi pertama untuk melihat ringkasan arus kas bulan ini',
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: AppDimens.md,
                                            vertical: AppDimens.md,
                                          ),
                                          onAction: () {
                                            Navigator.push(
                                              context,
                                              AppMotion.route(
                                                const AddTransactionScreen(),
                                              ),
                                            );
                                          },
                                          actionLabel: 'Tambah transaksi',
                                        ),
                                      )
                                    else
                                      _buildRecentTransactions(
                                        context,
                                        loaded.recentTransactions,
                                        isPrivacyEnabled: isPrivacyEnabled,
                                      ),
                                    const SizedBox(height: AppDimens.md),
                                    const CuanBannerAdWidget(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHomeShimmer() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.screenHorizontal,
        vertical: AppDimens.md,
      ),
      child: AppShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppShimmer.rectangular(width: 150, height: 22),
                    const SizedBox(height: 6),
                    AppShimmer.rectangular(width: 180, height: 12),
                  ],
                ),
                AppShimmer.rectangular(
                  width: 40,
                  height: 40,
                  borderRadius: AppDimens.radiusM,
                ),
              ],
            ),
            const SizedBox(height: AppDimens.s20),
            AppShimmer.rectangular(
              height: 174,
              borderRadius: AppDimens.radiusHero,
            ),
            const SizedBox(height: AppDimens.s20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(
                4,
                (_) => Column(
                  children: [
                    AppShimmer.rectangular(
                      width: 56,
                      height: 56,
                      borderRadius: AppDimens.radiusL,
                    ),
                    const SizedBox(height: AppDimens.sm),
                    AppShimmer.rectangular(width: 48, height: 10),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppDimens.lg),
            Row(
              children: List.generate(
                3,
                (i) => Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: i < 2 ? 10 : 0),
                    child: AppShimmer.rectangular(
                      height: 88,
                      borderRadius: AppDimens.radiusL,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppDimens.lg),
            AppShimmer.rectangular(
              height: 98,
              borderRadius: AppDimens.radiusCard,
            ),
            const SizedBox(height: AppDimens.lg),
            ...List.generate(
              3,
              (_) => Padding(
                padding: const EdgeInsets.only(bottom: AppDimens.sm),
                child: AppShimmer.rectangular(
                  height: 66,
                  borderRadius: AppDimens.radiusCard,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool get _isAiChatEnabled {
    if (widget.enableAiChatOverride != null) {
      return widget.enableAiChatOverride!;
    }
    if (sl.isRegistered<RemoteConfigService>()) {
      return sl<RemoteConfigService>().enableAIChat;
    }
    return false;
  }

  Widget _buildTopBar(BuildContext context) {
    final isLight = AppColors.isLight;
    final aiButton = _isAiChatEnabled
        ? AppInteractiveScale(
            key: const Key('topbar_cuan_ai_button'),
            enableHaptics: true,
            onTap: () {
              AudioService().playClick();
              Navigator.push(
                context,
                AppMotion.route(
                  BlocProvider(
                    create: (context) => sl<AIChatBloc>(),
                    child: const AIChatScreen(),
                  ),
                ),
              );
            },
            child: Semantics(
              button: true,
              label: 'Buka Asisten Keuangan',
              child: Container(
                height: 40,
                padding: const EdgeInsets.only(left: 8, right: 12),
                decoration: BoxDecoration(
                  color: isLight
                      ? AppColors.emeraldMuted
                      : AppColors.emeraldTint,
                  borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                  border: Border.all(color: AppColors.emeraldBorder, width: 1),
                  boxShadow: AppColors.cardShadow,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AssistantAvatar(size: 24),
                    const SizedBox(width: 6),
                    Text(
                      'Asisten',
                      style: AppStyles.caption.copyWith(
                        color: isLight
                            ? AppColors.primary
                            : AppColors.emeraldBright,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        : null;

    final notificationButton = AppInteractiveScale(
      enableHaptics: true,
      onTap: () {
        Navigator.push(context, AppMotion.route(const NotificationScreen()));
      },
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.surfaceGlass,
          shape: BoxShape.circle,
          boxShadow: AppColors.cardShadow,
        ),
        child: Icon(
          Icons.notifications_none_rounded,
          size: 20,
          color: AppColors.textPrimary,
        ),
      ),
    );

    return Row(
      children: [
        CuanFlowBrandHeader(
          logoSize: 26,
          fontSize: 18,
          accentTextColor: AppColors.primary,
        ),
        const Spacer(),
        if (aiButton != null) ...[
          aiButton,
          const SizedBox(width: AppDimens.sm),
        ],
        notificationButton,
      ],
    );
  }

  Widget _buildGreetingBlock() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Halo, $_userName 👋',
          style: AppStyles.greetingTitle.copyWith(
            fontSize: 21,
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          'Semangat mengelola keuangan!',
          style: AppStyles.caption.copyWith(color: AppColors.textSecondary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildHeroBalanceCard(
    HomeLoaded state, {
    required bool isPrivacyEnabled,
  }) {
    final isLight = AppColors.isLight;
    final percent = state.balanceChangePercent;
    final hasSparkline = state.balanceSparklinePoints.length >= 2;

    Widget trendPill;
    if (percent != null) {
      final isUp = percent >= 0;
      final formattedPct =
          '${isUp ? '+' : ''}${percent.toStringAsFixed(percent.abs() >= 10 ? 0 : 1)}%';
      final badgeAccent = isUp
          ? (isLight ? AppColors.positive : AppColors.emeraldBright)
          : AppColors.negative;
      trendPill = Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.heroPillBackground,
          borderRadius: BorderRadius.circular(AppDimens.radiusPill),
          border: Border.all(
            color: isLight
                ? AppColors.hairlineStrong
                : badgeAccent.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isUp
                  ? Icons.arrow_drop_up_rounded
                  : Icons.arrow_drop_down_rounded,
              size: 16,
              color: badgeAccent,
            ),
            Text(
              '$formattedPct ',
              style: AppStyles.percentMono.copyWith(
                fontSize: 11.5,
                color: badgeAccent,
              ),
            ),
            Text(
              'dari bulan lalu',
              style: AppStyles.caption.copyWith(
                fontSize: 11,
                color: AppColors.heroTextSecondary,
              ),
            ),
          ],
        ),
      );
    } else {
      trendPill = Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.heroPillBackground,
          borderRadius: BorderRadius.circular(AppDimens.radiusPill),
          border: Border.all(
            color: isLight
                ? AppColors.hairlineStrong
                : Colors.white.withValues(alpha: 0.12),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLight) ...[
              Icon(
                Icons.calendar_today_rounded,
                size: 12,
                color: AppColors.heroTextSecondary,
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                state.recentTransactions.isEmpty
                    ? _currentPeriodLabel()
                    : '${_currentPeriodLabel()} · Bulan awal',
                style: AppStyles.caption.copyWith(
                  fontSize: 11,
                  color: AppColors.heroTextPrimary.withValues(alpha: 0.85),
                  fontWeight: isLight ? FontWeight.w500 : FontWeight.w400,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    return FintechHeroCard(
      padding: EdgeInsets.fromLTRB(
        AppDimens.s20,
        AppDimens.s20,
        AppDimens.s20,
        hasSparkline ? 54 : AppDimens.s20,
      ),
      backgroundOverlay: hasSparkline
          ? Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                height: 62,
                width: double.infinity,
                child: CustomPaint(
                  painter: _BalanceSparklinePainter(
                    points: state.balanceSparklinePoints,
                  ),
                ),
              ),
            )
          : isLight
          ? Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 14, bottom: 8),
                child: _buildRoseHeroBarsDecoration(),
              ),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: isLight ? 34 : 22,
                    height: isLight ? 34 : 22,
                    decoration: BoxDecoration(
                      color: isLight
                          ? AppColors.primary
                          : AppColors.emeraldBright.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.account_balance_wallet_rounded,
                      size: isLight ? 18 : 13,
                      color: isLight ? Colors.white : AppColors.emeraldBright,
                    ),
                  ),
                  const SizedBox(width: AppDimens.sm),
                  Text(
                    'Saldo Total',
                    style: AppStyles.bodyMedium.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.heroTextPrimary.withValues(alpha: 0.88),
                    ),
                  ),
                ],
              ),
              GestureDetector(
                onTap: () => context.read<PrivacyCubit>().togglePrivacy(),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    isPrivacyEnabled
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 20,
                    color: AppColors.heroTextPrimary.withValues(alpha: 0.85),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimens.s12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: AppValueSwitcher(
              child: Text(
                isPrivacyEnabled
                    ? 'Rp ••••••••'
                    : _formatCurrency(state.totalBalance),
                key: ValueKey<String>(
                  isPrivacyEnabled
                      ? 'hidden'
                      : state.totalBalance.toStringAsFixed(0),
                ),
                style: AppStyles.figureHero.copyWith(
                  fontSize: 36,
                  color: AppColors.heroTextPrimary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1.0,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppDimens.md),
          trendPill,
        ],
      ),
    );
  }

  Widget _buildRoseHeroBarsDecoration() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final h in const [14.0, 22.0, 32.0, 44.0])
          Container(
            width: 8,
            height: h,
            margin: const EdgeInsets.only(left: 5),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.primary.withValues(alpha: 0.45),
                  AppColors.emeraldBright.withValues(alpha: 0.12),
                ],
              ),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    final isLight = AppColors.isLight;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Showcase(
            key: _addTrxKey,
            description: 'Tambah transaksi pemasukan atau pengeluaran baru',
            child: FintechActionBubble(
              icon: Icons.add_rounded,
              label: 'Tambah\nTransaksi',
              accentColor: AppColors.primary,
              onTap: () {
                Navigator.push(
                  context,
                  AppMotion.route(const AddTransactionScreen()),
                );
              },
            ),
          ),
        ),
        const SizedBox(width: AppDimens.sm),
        Expanded(
          child: Showcase(
            key: _scanKey,
            description: 'Scan gambar struk otomatis dengan AI',
            child: FintechActionBubble(
              icon: Icons.document_scanner_outlined,
              label: 'Scan Struk\nAI',
              accentColor: isLight ? AppColors.purple : AppColors.info,
              onTap: _openReceiptScanner,
            ),
          ),
        ),
        const SizedBox(width: AppDimens.sm),
        Expanded(
          child: FintechActionBubble(
            icon: Icons.description_outlined,
            label: 'Laporan',
            accentColor: isLight ? AppColors.info : AppColors.positive,
            onTap: () {
              Navigator.push(
                context,
                AppMotion.route(const AllTimeReportScreen()),
              );
            },
          ),
        ),
        const SizedBox(width: AppDimens.sm),
        Expanded(
          child: FintechActionBubble(
            icon: Icons.pie_chart_outline_rounded,
            label: 'Budget',
            accentColor: AppColors.warning,
            onTap: () => MainScreen.switchTab(3),
          ),
        ),
      ],
    );
  }

  Widget _buildMonthlySummary(
    BuildContext context,
    HomeLoaded state, {
    required bool isPrivacyEnabled,
  }) {
    final net = state.monthlyNetCashflow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FintechSectionHeader(
          title: 'Ringkasan Bulan Ini',
          actionLabel: 'Lihat Detail',
          onActionTap: () {
            Navigator.push(
              context,
              AppMotion.route(const ExpenseAnalysisScreen()),
            );
          },
        ),
        const SizedBox(height: AppDimens.s12),
        FintechSummaryStrip(
          items: [
            FintechSummaryItem(
              label: 'Pemasukan',
              value: isPrivacyEnabled
                  ? 'Rp •••••'
                  : _formatCurrency(state.monthlyIncome),
              icon: Icons.arrow_upward_rounded,
              accentColor: AppColors.positive,
              valueColor: AppColors.positive,
              onTap: () => MainScreen.switchTab(1),
            ),
            FintechSummaryItem(
              label: 'Pengeluaran',
              value: isPrivacyEnabled
                  ? 'Rp •••••'
                  : _formatCurrency(state.monthlyExpenses),
              icon: Icons.arrow_downward_rounded,
              accentColor: AppColors.negative,
              valueColor: AppColors.negative,
              onTap: () {
                Navigator.push(
                  context,
                  AppMotion.route(const ExpenseAnalysisScreen()),
                );
              },
            ),
            FintechSummaryItem(
              label: 'Sisa',
              value: isPrivacyEnabled ? 'Rp •••••' : _formatCurrency(net),
              icon: Icons.account_balance_wallet_outlined,
              accentColor: net >= 0
                  ? (AppColors.isLight ? AppColors.purple : AppColors.info)
                  : AppColors.negative,
              valueColor: net >= 0 ? AppColors.textPrimary : AppColors.negative,
              onTap: () => MainScreen.switchTab(2),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFinancialGoalsSection(
    BuildContext context, {
    required bool isPrivacyEnabled,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FintechSectionHeader(
          title: 'Tujuan Finansial Anda',
          actionLabel: 'Lihat Semua',
          onActionTap: () {
            Navigator.push(context, AppMotion.route(const SavingsScreen()));
          },
        ),
        const SizedBox(height: AppDimens.s12),
        BlocBuilder<SavingsBloc, SavingsState>(
          builder: (context, state) {
            if (state is SavingsLoading) {
              return AppShimmer(
                child: AppShimmer.rectangular(
                  height: 76,
                  borderRadius: AppDimens.radiusL,
                ),
              );
            }

            List<SavingsGoalEntity> goals = const [];
            if (state is SavingsLoaded) {
              goals = state.goals;
            }

            if (goals.isEmpty) {
              return AppInteractiveScale(
                onTap: () {
                  Navigator.push(
                    context,
                    AppMotion.route(const SavingsScreen()),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppDimens.xs),
                  child: Row(
                    children: [
                      FintechIconBadge(
                        icon: Icons.flag_rounded,
                        color: AppColors.primary,
                        size: 44,
                        iconSize: 20,
                        isCircle: true,
                      ),
                      const SizedBox(width: AppDimens.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Belum ada target tabungan',
                              style: AppStyles.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Buat tujuan finansial untuk memantau progres tabungan Anda',
                              style: AppStyles.caption.copyWith(
                                color: AppColors.textSecondary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                ),
              );
            }

            final activeGoals = goals.where((g) => !g.isAchieved).toList();
            final featuredGoal = activeGoals.isNotEmpty
                ? activeGoals.first
                : goals.first;
            final double progress = featuredGoal.targetAmount > 0
                ? (featuredGoal.currentAmount / featuredGoal.targetAmount)
                      .clamp(0.0, 1.0)
                : 0.0;
            final int pct = (progress * 100).round();
            final double totalSavings = goals.fold(
              0.0,
              (sum, g) => sum + g.currentAmount,
            );

            return AppInteractiveScale(
              onTap: () {
                Navigator.push(context, AppMotion.route(const SavingsScreen()));
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppDimens.xs),
                child: Row(
                  children: [
                    FintechIconBadge(
                      icon: featuredGoal.isAchieved
                          ? Icons.emoji_events_rounded
                          : Icons.track_changes_rounded,
                      color: featuredGoal.isAchieved
                          ? AppColors.warning
                          : AppColors.primary,
                      size: 46,
                      iconSize: 22,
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
                                  featuredGoal.title,
                                  style: AppStyles.bodyMedium.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: AppDimens.sm),
                              Text(
                                '$pct%',
                                style: AppStyles.percentMono.copyWith(
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppDimens.sm),
                          FintechProgressBar(
                            progress: progress,
                            color: featuredGoal.isAchieved
                                ? AppColors.warning
                                : AppColors.primary,
                          ),
                          const SizedBox(height: AppDimens.sm),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  isPrivacyEnabled
                                      ? 'Rp •••••• / Rp ••••••'
                                      : '${_formatCurrency(featuredGoal.currentAmount)} / ${_formatCurrency(featuredGoal.targetAmount)}',
                                  style: AppStyles.metaMono.copyWith(
                                    fontSize: 11.5,
                                    color: AppColors.textSecondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (goals.length > 1) ...[
                                const SizedBox(width: AppDimens.sm),
                                Text(
                                  '${goals.length} target · ${isPrivacyEnabled ? 'Rp •••' : _formatCurrency(totalSavings)}',
                                  style: AppStyles.caption.copyWith(
                                    fontSize: 10.5,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildBudgetAndDebtRow(
    BuildContext context, {
    required bool isPrivacyEnabled,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppDimens.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceSection,
        borderRadius: BorderRadius.circular(AppDimens.radiusXL),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _buildBudgetSummaryCard(
                context,
                isPrivacyEnabled: isPrivacyEnabled,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimens.s12),
              child: VerticalDivider(
                width: 1,
                thickness: 1,
                color: AppColors.hairline,
              ),
            ),
            Expanded(
              child: _buildDebtSummaryCard(
                context,
                isPrivacyEnabled: isPrivacyEnabled,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBudgetSummaryCard(
    BuildContext context, {
    required bool isPrivacyEnabled,
  }) {
    return AppInteractiveScale(
      onTap: () => MainScreen.switchTab(3),
      pressedScale: 0.97,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(Icons.pie_chart_rounded, color: AppColors.warning, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Anggaran',
                  style: AppStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimens.s12),
          BlocBuilder<BudgetBloc, BudgetState>(
            builder: (context, state) {
              if (state is BudgetLoaded && state.budgets.isNotEmpty) {
                final ratio = state.totalBudget > 0
                    ? (state.totalSpent / state.totalBudget)
                    : 0.0;
                final pct = (ratio * 100).round();
                final barColor = pct >= 90
                    ? AppColors.negative
                    : (pct >= 80 ? AppColors.warning : AppColors.primary);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              isPrivacyEnabled
                                  ? 'Rp ••••••'
                                  : _formatCurrency(state.totalSpent),
                              style: AppStyles.figureCompact.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '$pct%',
                          style: AppStyles.percentMono.copyWith(
                            fontSize: 11,
                            color: barColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    FintechProgressBar(
                      progress: ratio,
                      color: barColor,
                      height: 5,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isPrivacyEnabled
                          ? 'dari Rp ••••••'
                          : 'dari ${_formatCurrency(state.totalBudget)}',
                      style: AppStyles.caption.copyWith(fontSize: 10.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Belum diatur',
                    style: AppStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Atur batas bulanan',
                    style: AppStyles.caption.copyWith(fontSize: 11),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDebtSummaryCard(
    BuildContext context, {
    required bool isPrivacyEnabled,
  }) {
    return AppInteractiveScale(
      onTap: () {
        Navigator.push(context, AppMotion.route(const DebtScreen()));
      },
      pressedScale: 0.97,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance_outlined,
                color: AppColors.purple,
                size: 16,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Hutang & Piutang',
                  style: AppStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimens.s12),
          BlocBuilder<DebtBloc, DebtState>(
            builder: (context, state) {
              double totalHutang = 0;
              double totalPiutang = 0;
              if (state is DebtLoaded) {
                for (final debt in state.debts) {
                  final remaining = debt.amount - debt.paidAmount;
                  if (remaining > 0) {
                    if (debt.type == 'hutang') {
                      totalHutang += remaining;
                    } else if (debt.type == 'piutang') {
                      totalPiutang += remaining;
                    }
                  }
                }
              }
              return Column(
                children: [
                  _buildCompactDebtRow(
                    label: 'Hutang',
                    value: isPrivacyEnabled
                        ? 'Rp ••••'
                        : _formatCurrency(totalHutang),
                    color: AppColors.negative,
                  ),
                  const SizedBox(height: 6),
                  _buildCompactDebtRow(
                    label: 'Piutang',
                    value: isPrivacyEnabled
                        ? 'Rp ••••'
                        : _formatCurrency(totalPiutang),
                    color: AppColors.positive,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCompactDebtRow({
    required String label,
    required String value,
    required Color color,
  }) {
    return Row(
      children: [
        LedgerIndicator(color: color, height: 14),
        const SizedBox(width: 6),
        Text(label, style: AppStyles.caption.copyWith(fontSize: 11)),
        const SizedBox(width: 4),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: AppStyles.metaMono.copyWith(
                fontSize: 11.5,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExpenseAnalysis(Map<String, double> expenseData) {
    final totalExpense = expenseData.values.fold(0.0, (sum, val) => sum + val);
    final sortedEntries = expenseData.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    List<MapEntry<String, double>> displayEntries = [];
    if (sortedEntries.length > 5) {
      displayEntries = sortedEntries.sublist(0, 4);
      double othersSum = 0;
      for (int i = 4; i < sortedEntries.length; i++) {
        othersSum += sortedEntries[i].value;
      }
      displayEntries.add(MapEntry('Lainnya', othersSum));
    } else {
      displayEntries = sortedEntries;
    }

    final List<double> ratios = [];
    final List<Color> itemColors = [];
    final List<Widget> legendItems = [];

    for (int i = 0; i < displayEntries.length; i++) {
      final entry = displayEntries[i];
      final percentage = totalExpense > 0 ? entry.value / totalExpense : 0.0;
      final percentStr = '${(percentage * 100).toStringAsFixed(0)}%';
      final color =
          AppColors.categoryPalette[i % AppColors.categoryPalette.length];

      ratios.add(percentage);
      itemColors.add(color);
      legendItems.add(_buildLegendItem(entry.key, percentStr, color, i == 0));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FintechSectionHeader(
          title: 'Pengeluaran Bulan Ini',
          actionLabel: 'Analitik',
          onActionTap: () => MainScreen.switchTab(2),
        ),
        const SizedBox(height: AppDimens.md),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppDimens.xs),
          child: Row(
            children: [
              SizedBox(
                width: 108,
                height: 108,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(108, 108),
                      painter: DonutChartPainter(
                        ratios: ratios,
                        colors: itemColors,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${displayEntries.length}',
                          style: AppStyles.figureMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text('kategori', style: AppStyles.caption),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppDimens.lg),
              Expanded(child: Column(children: legendItems)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegendItem(
    String label,
    String percent,
    Color color,
    bool isLeading,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppDimens.sm),
          Expanded(
            child: Text(
              label,
              style: AppStyles.bodyText.copyWith(
                fontSize: 13,
                color: isLeading
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: AppDimens.sm),
          Text(
            percent,
            style: AppStyles.percentMono.copyWith(
              color: isLeading
                  ? AppColors.textPrimary
                  : AppColors.textSecondary,
              fontWeight: isLeading ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentTransactions(
    BuildContext context,
    List<TransactionEntity> transactions, {
    required bool isPrivacyEnabled,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FintechSectionHeader(
          title: 'Transaksi Terakhir',
          actionLabel: 'Lihat Semua',
          onActionTap: () => MainScreen.switchTab(1),
        ),
        const SizedBox(height: AppDimens.sm),
        Column(
          children: transactions.asMap().entries.map((entry) {
            final idx = entry.key;
            final trx = entry.value;
            final isLast = idx == transactions.length - 1;
            final isIncome = trx.type == 'income';
            final amountStr = isPrivacyEnabled
                ? 'Rp ••••••'
                : _formatCurrency(trx.amount);
            final finalAmountStr = isPrivacyEnabled
                ? amountStr
                : (isIncome ? '+$amountStr' : '-$amountStr');
            final dateStr = DateFormat(
              'dd MMM • HH:mm',
              'id_ID',
            ).format(trx.date);
            final categoryLabel = trx.categoryName ?? 'Lainnya';
            final badgeColor = _categoryColor(trx.categoryName, isIncome);

            return Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        AppMotion.route(
                          TransactionDetailScreen(transaction: trx),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(AppDimens.radiusM),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppDimens.s12,
                        horizontal: AppDimens.xs,
                      ),
                      child: Row(
                        children: [
                          FintechIconBadge(
                            icon: _categoryIcon(trx.categoryName, isIncome),
                            color: badgeColor,
                            size: 40,
                            iconSize: 19,
                            isCircle: true,
                          ),
                          const SizedBox(width: AppDimens.s12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  trx.title.isNotEmpty
                                      ? trx.title
                                      : (trx.notes?.isNotEmpty == true
                                            ? trx.notes!
                                            : categoryLabel),
                                  style: AppStyles.bodyMedium.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$dateStr · $categoryLabel',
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
                          Text(
                            finalAmountStr,
                            style: AppStyles.figureCompact.copyWith(
                              fontWeight: FontWeight.w700,
                              color: isIncome
                                  ? AppColors.positive
                                  : AppColors.negative,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (!isLast) const FintechHairlineDivider(indent: 56),
              ],
            );
          }).toList(),
        ),
      ],
    );
  }
}

/// Smooth emerald area sparkline driven strictly by real cumulative balance points.
class _BalanceSparklinePainter extends CustomPainter {
  final List<double> points;

  _BalanceSparklinePainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    final minVal = points.reduce(math.min);
    final maxVal = points.reduce(math.max);
    final range = maxVal - minVal;

    final List<Offset> offsets = [];
    final dx = size.width / (points.length - 1);
    const topPad = 10.0;
    const bottomPad = 12.0;
    final usableHeight = size.height - topPad - bottomPad;

    for (int i = 0; i < points.length; i++) {
      final normalized = range == 0 ? 0.5 : (points[i] - minVal) / range;
      final y = size.height - bottomPad - (normalized * usableHeight);
      offsets.add(Offset(i * dx, y));
    }

    final linePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (int i = 0; i < offsets.length - 1; i++) {
      final p0 = offsets[i];
      final p1 = offsets[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.emeraldBright.withValues(alpha: 0.28),
          AppColors.emeraldBright.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = AppColors.emeraldBright.withValues(alpha: 0.85)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(linePath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _BalanceSparklinePainter oldDelegate) =>
      oldDelegate.points != points;
}

class DonutChartPainter extends CustomPainter {
  final List<double> ratios;
  final List<Color> colors;

  DonutChartPainter({required this.ratios, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 14;
    final Rect rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: (size.width - strokeWidth) / 2,
    );

    double startAngle = -1.5708;
    const double gap = 0.04;

    for (int i = 0; i < ratios.length; i++) {
      final double fullSweep = ratios[i] * 2 * 3.14159;
      final double sweepAngle = ratios.length > 1
          ? (fullSweep - gap).clamp(0.02, fullSweep)
          : fullSweep;
      final Paint paint = Paint()
        ..color = colors[i]
        ..strokeWidth = strokeWidth
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(rect, startAngle, sweepAngle, false, paint);
      startAngle += fullSweep;
    }
  }

  @override
  bool shouldRepaint(covariant DonutChartPainter oldDelegate) =>
      oldDelegate.ratios != ratios || oldDelegate.colors != colors;
}
