import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/app_shimmer.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../../core/widgets/ledger_indicator.dart';
import '../../../history/presentation/pages/category_history_screen.dart';
import '../../../home/presentation/pages/expense_analysis_screen.dart';
import '../bloc/analytics_bloc.dart';
import '../bloc/analytics_event.dart';
import '../bloc/analytics_state.dart';

class AnalyticsScreen extends StatefulWidget {
  final bool autoLoad;

  const AnalyticsScreen({super.key, this.autoLoad = true});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  DateTime _selectedDate = DateTime.now();
  String _userId = '';
  int _selectedTab = 0; // 0 = Pengeluaran, 1 = Pemasukan
  int _touchedIndex = -1;

  @override
  void initState() {
    super.initState();
    if (widget.autoLoad) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        _userId = user.uid;
        context.read<AnalyticsBloc>().add(
          LoadAnalyticsEvent(_userId, _selectedDate),
        );
      }
    }
  }

  void _changeMonth(int offset) {
    setState(() {
      _selectedDate = DateTime(
        _selectedDate.year,
        _selectedDate.month + offset,
        1,
      );
      _touchedIndex = -1;
    });
    if (_userId.isNotEmpty) {
      context.read<AnalyticsBloc>().add(
        LoadAnalyticsEvent(_userId, _selectedDate),
      );
    }
  }

  Future<void> _pickMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Pilih Bulan Analitik',
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = DateTime(picked.year, picked.month, 1);
        _touchedIndex = -1;
      });
      if (_userId.isNotEmpty) {
        context.read<AnalyticsBloc>().add(
          LoadAnalyticsEvent(_userId, _selectedDate),
        );
      }
    }
  }

  String _shortMonthLabel(DateTime date) {
    final str = DateFormat('MMM yyyy', 'id_ID').format(date);
    if (str.isEmpty) return str;
    return str[0].toUpperCase() + str.substring(1);
  }

  String _compactRupiah(double amount) {
    if (amount.abs() >= 1000000000) {
      return 'Rp ${(amount / 1000000000).toStringAsFixed(1)} M';
    }
    if (amount.abs() >= 1000000) {
      final val = amount / 1000000;
      return 'Rp ${val.toStringAsFixed(val >= 10 ? 1 : 2)} jt';
    }
    if (amount.abs() >= 1000) {
      return 'Rp ${(amount / 1000).toStringAsFixed(0)} rb';
    }
    return 'Rp ${amount.toStringAsFixed(0)}';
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
          centerTitle: false,
          title: Text('Analitik Keuangan', style: AppStyles.heading2),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: AppDimens.screenHorizontal),
              child: Center(
                child: AppInteractiveScale(
                  enableHaptics: true,
                  onTap: _pickMonth,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceGlass,
                      borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _shortMonthLabel(_selectedDate),
                          style: AppStyles.caption.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppColors.textSecondary,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: BlocBuilder<AnalyticsBloc, AnalyticsState>(
          builder: (context, state) {
            if (state is AnalyticsInitial || state is AnalyticsLoading) {
              return _buildShimmerLoading();
            }

            if (state is AnalyticsError) {
              return Center(
                child: EmptyState(
                  title: 'Gagal memuat analitik',
                  subtitle: state.message,
                  actionLabel: 'Coba lagi',
                  onAction: () {
                    if (_userId.isNotEmpty) {
                      context.read<AnalyticsBloc>().add(
                        LoadAnalyticsEvent(_userId, _selectedDate),
                      );
                    }
                  },
                ),
              );
            }

            if (state is AnalyticsLoaded) {
              final isExpenseTab = _selectedTab == 0;
              final activeCategories = isExpenseTab
                  ? state.expenses
                  : state.incomes;
              final activeTotal = isExpenseTab
                  ? state.totalExpense
                  : state.totalIncome;

              return AnimationLimiter(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppDimens.screenHorizontal,
                    AppDimens.sm,
                    AppDimens.screenHorizontal,
                    AppDimens.xl * 2,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                        _buildMonthStepper(state.currentMonth),
                        const SizedBox(height: AppDimens.s12),
                        _buildOverviewStrip(state),
                        const SizedBox(height: AppDimens.md),
                        FintechSegmentedControl(
                          labels: const ['Pengeluaran', 'Pemasukan'],
                          selectedIndex: _selectedTab,
                          onChanged: (idx) {
                            setState(() {
                              _selectedTab = idx;
                              _touchedIndex = -1;
                            });
                          },
                        ),
                        const SizedBox(height: AppDimens.lg),
                        AppValueSwitcher(
                          duration: AppMotion.normal,
                          child: KeyedSubtree(
                            key: ValueKey<String>(
                              'donut_${isExpenseTab}_${activeTotal.toStringAsFixed(0)}',
                            ),
                            child: _buildDonutCard(
                              categories: activeCategories,
                              total: activeTotal,
                              isExpense: isExpenseTab,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppDimens.lg),
                        const FintechHairlineDivider(),
                        const SizedBox(height: AppDimens.lg),
                        _buildSixMonthTrendCard(
                          trends: state.sixMonthTrends,
                          isExpense: isExpenseTab,
                        ),
                        if (activeCategories.isNotEmpty) ...[
                          const SizedBox(height: AppDimens.lg),
                          _buildCategoryBreakdown(
                            categories: activeCategories,
                            month: state.currentMonth,
                            isExpense: isExpenseTab,
                          ),
                        ],
                        const SizedBox(height: AppDimens.lg),
                        _buildDeepAnalysisBanner(context),
                      ],
                    ),
                  ),
                ),
              );
            }

            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  Widget _buildMonthStepper(DateTime month) {
    final fullMonth = DateFormat('MMMM yyyy', 'id_ID').format(month);
    final label = fullMonth.isEmpty
        ? fullMonth
        : fullMonth[0].toUpperCase() + fullMonth.substring(1);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceSection,
        borderRadius: BorderRadius.circular(AppDimens.radiusL),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => _changeMonth(-1),
            icon: Icon(
              Icons.chevron_left_rounded,
              color: AppColors.textSecondary,
              size: 22,
            ),
          ),
          Text(
            label,
            style: AppStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => _changeMonth(1),
            icon: Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textSecondary,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewStrip(AnalyticsLoaded state) {
    final net = state.netCashflow;
    return FintechSummaryStrip(
      items: [
        FintechSummaryItem(
          label: 'Pemasukan',
          value: AppHelpers.formatCurrencyIdr(state.totalIncome),
          icon: Icons.arrow_upward_rounded,
          accentColor: AppColors.positive,
          valueColor: AppColors.positive,
          onTap: () => setState(() {
            _selectedTab = 1;
            _touchedIndex = -1;
          }),
        ),
        FintechSummaryItem(
          label: 'Pengeluaran',
          value: AppHelpers.formatCurrencyIdr(state.totalExpense),
          icon: Icons.arrow_downward_rounded,
          accentColor: AppColors.negative,
          valueColor: AppColors.negative,
          onTap: () => setState(() {
            _selectedTab = 0;
            _touchedIndex = -1;
          }),
        ),
        FintechSummaryItem(
          label: 'Selisih',
          value: AppHelpers.formatCurrencyIdr(net),
          icon: Icons.balance_rounded,
          accentColor: net >= 0
              ? (AppColors.isLight ? AppColors.purple : AppColors.info)
              : AppColors.negative,
          valueColor: net >= 0 ? AppColors.textPrimary : AppColors.negative,
        ),
      ],
    );
  }

  Widget _buildDonutCard({
    required List<CategoryExpenseData> categories,
    required double total,
    required bool isExpense,
  }) {
    if (categories.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceSection,
          borderRadius: BorderRadius.circular(AppDimens.radiusXL),
        ),
        child: EmptyState(
          title: isExpense ? 'Belum ada pengeluaran' : 'Belum ada pemasukan',
          subtitle: isExpense
              ? 'Tidak ada transaksi pengeluaran untuk dianalisis pada bulan ini.'
              : 'Tidak ada transaksi pemasukan untuk dianalisis pada bulan ini.',
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.md,
            vertical: AppDimens.md,
          ),
        ),
      );
    }

    final topLegend = categories.take(4).toList();
    double othersPct = 0;
    if (categories.length > 4) {
      for (int i = 4; i < categories.length; i++) {
        othersPct += categories[i].percentage;
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppDimens.xs),
      child: Row(
        children: [
          SizedBox(
            width: 154,
            height: 154,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    pieTouchData: PieTouchData(
                      touchCallback: (FlTouchEvent event, pieTouchResponse) {
                        setState(() {
                          if (!event.isInterestedForInteractions ||
                              pieTouchResponse == null ||
                              pieTouchResponse.touchedSection == null) {
                            _touchedIndex = -1;
                            return;
                          }
                          _touchedIndex = pieTouchResponse
                              .touchedSection!
                              .touchedSectionIndex;
                        });
                      },
                    ),
                    borderData: FlBorderData(show: false),
                    sectionsSpace: categories.length > 1 ? 2 : 0,
                    centerSpaceRadius: 48,
                    sections: categories.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final item = entry.value;
                      final isTouched = idx == _touchedIndex;
                      return PieChartSectionData(
                        color: item.color,
                        value: item.amount,
                        title: '',
                        radius: isTouched ? 26 : 21,
                      );
                    }).toList(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _compactRupiah(total),
                          style: AppStyles.figureCompact.copyWith(
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Total',
                        style: AppStyles.caption.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppDimens.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...topLegend.map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: item.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: AppDimens.sm),
                        Expanded(
                          child: Text(
                            item.categoryName,
                            style: AppStyles.caption.copyWith(
                              color: AppColors.textPrimary,
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${item.percentage.toStringAsFixed(0)}%',
                          style: AppStyles.percentMono.copyWith(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (othersPct > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: AppColors.textMuted,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: AppDimens.sm),
                        Expanded(
                          child: Text(
                            'Lainnya',
                            style: AppStyles.caption.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Text(
                          '${othersPct.toStringAsFixed(0)}%',
                          style: AppStyles.percentMono.copyWith(
                            fontSize: 11.5,
                            color: AppColors.textMuted,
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
    );
  }

  Widget _buildSixMonthTrendCard({
    required List<MonthlyTrendPoint> trends,
    required bool isExpense,
  }) {
    final values = trends.map((p) => isExpense ? p.expense : p.income).toList();
    final double maxVal = values.isEmpty
        ? 0
        : values.reduce((a, b) => a > b ? a : b);

    return Container(
      padding: const EdgeInsets.all(AppDimens.s20),
      decoration: BoxDecoration(
        color: AppColors.surfaceSection,
        borderRadius: BorderRadius.circular(AppDimens.radiusXL),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FintechSectionHeader(
            title: 'Tren 6 Bulan Terakhir',
            trailing: maxVal > 0
                ? Text(
                    _compactRupiah(values.last),
                    style: AppStyles.percentMono.copyWith(
                      color: isExpense ? AppColors.primary : AppColors.positive,
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 4),
          Text(
            isExpense
                ? 'Total pengeluaran bulanan (data asli)'
                : 'Total pemasukan bulanan (data asli)',
            style: AppStyles.caption,
          ),
          const SizedBox(height: AppDimens.lg),
          if (maxVal <= 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppDimens.md),
              child: Center(
                child: Text(
                  'Belum ada data ${isExpense ? 'pengeluaran' : 'pemasukan'} dalam 6 bulan terakhir.',
                  style: AppStyles.caption,
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            SizedBox(
              height: 152,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: trends.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final point = entry.value;
                  final val = isExpense ? point.expense : point.income;
                  final isCurrent = idx == trends.length - 1;
                  final barHeight = maxVal > 0 ? (val / maxVal) * 108.0 : 0.0;
                  final monthLbl = DateFormat(
                    'MMM',
                    'id_ID',
                  ).format(point.month);

                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (val > 0)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _compactRupiah(val).replaceAll('Rp ', ''),
                                style: AppStyles.metaMono.copyWith(
                                  fontSize: 9.5,
                                  color: isCurrent
                                      ? AppColors.emeraldBright
                                      : AppColors.textMuted,
                                ),
                              ),
                            ),
                          ),
                        AnimatedContainer(
                          duration: AppDimens.durationEnter,
                          curve: AppDimens.motionCurve,
                          width: 24,
                          height: val > 0 ? barHeight.clamp(8.0, 108.0) : 4.0,
                          decoration: BoxDecoration(
                            gradient: isCurrent
                                ? LinearGradient(
                                    colors: [
                                      AppColors.emeraldBright,
                                      AppColors.primary,
                                    ],
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                  )
                                : null,
                            color: isCurrent
                                ? null
                                : (val > 0
                                      ? AppColors.primary.withValues(
                                          alpha: 0.45,
                                        )
                                      : AppColors.surfaceElevated),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: AppDimens.sm),
                        Text(
                          monthLbl,
                          style: AppStyles.caption.copyWith(
                            fontSize: 11,
                            color: isCurrent
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                            fontWeight: isCurrent
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCategoryBreakdown({
    required List<CategoryExpenseData> categories,
    required DateTime month,
    required bool isExpense,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FintechSectionHeader(
          title: isExpense ? 'Rincian Pengeluaran' : 'Rincian Pemasukan',
          trailing: Text('Ketuk kategori', style: AppStyles.caption),
        ),
        const SizedBox(height: AppDimens.s12),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceSection,
            borderRadius: BorderRadius.circular(AppDimens.radiusXL),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppDimens.radiusXL),
            child: Column(
              children: categories.asMap().entries.map((entry) {
                final idx = entry.key;
                final item = entry.value;
                final isLast = idx == categories.length - 1;

                return Column(
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            AppMotion.route(
                              CategoryHistoryScreen(
                                categoryName: item.categoryName,
                                month: month,
                                categoryColor: item.color,
                              ),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppDimens.md,
                            vertical: AppDimens.s12,
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  LedgerIndicator(
                                    color: item.color,
                                    height: 28,
                                  ),
                                  const SizedBox(width: AppDimens.s12),
                                  Expanded(
                                    child: Text(
                                      item.categoryName,
                                      style: AppStyles.bodyMedium.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: AppDimens.sm),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        AppHelpers.formatCurrencyIdr(
                                          item.amount,
                                        ),
                                        style: AppStyles.figureCompact.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '${item.percentage.toStringAsFixed(1)}%',
                                        style: AppStyles.metaMono.copyWith(
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: AppDimens.xs),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: AppDimens.iconM,
                                    color: AppColors.textMuted,
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppDimens.sm),
                              FintechProgressBar(
                                progress: item.percentage / 100,
                                color: item.color,
                                height: 5,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (!isLast) const FintechHairlineDivider(indent: 28),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDeepAnalysisBanner(BuildContext context) {
    final isLight = AppColors.isLight;
    final accent = isLight ? AppColors.primary : AppColors.emeraldBright;
    return AppInteractiveScale(
      enableHaptics: true,
      onTap: () {
        Navigator.push(context, AppMotion.route(const ExpenseAnalysisScreen()));
      },
      child: FintechHeroCard(
        gradient: AppColors.aiAccentGradient,
        padding: const EdgeInsets.all(AppDimens.md),
        child: Row(
          children: [
            FintechIconBadge(
              icon: Icons.insights_rounded,
              color: accent,
              size: 42,
              iconSize: 20,
              isCircle: true,
            ),
            const SizedBox(width: AppDimens.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Analisis Mendalam',
                    style: AppStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Lihat tren mingguan & perbandingan bulan lalu',
                    style: AppStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: accent),
          ],
        ),
      ),
    );
  }

  Widget _buildShimmerLoading() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimens.screenHorizontal),
      child: AppShimmer(
        child: Column(
          children: [
            AppShimmer.rectangular(height: 46, borderRadius: AppDimens.radiusM),
            const SizedBox(height: AppDimens.s12),
            Row(
              children: List.generate(
                3,
                (i) => Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: i < 2 ? 10 : 0),
                    child: AppShimmer.rectangular(
                      height: 82,
                      borderRadius: AppDimens.radiusL,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppDimens.md),
            AppShimmer.rectangular(
              height: 44,
              borderRadius: AppDimens.radiusPill,
            ),
            const SizedBox(height: AppDimens.md),
            AppShimmer.rectangular(
              height: 196,
              borderRadius: AppDimens.radiusCard,
            ),
            const SizedBox(height: AppDimens.lg),
            AppShimmer.rectangular(
              height: 210,
              borderRadius: AppDimens.radiusCard,
            ),
          ],
        ),
      ),
    );
  }
}
