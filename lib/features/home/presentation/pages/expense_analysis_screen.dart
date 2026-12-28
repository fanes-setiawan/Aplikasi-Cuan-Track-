import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/services/ad_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/app_shimmer.dart';
import '../../../../core/widgets/cuan_banner_ad_widget.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../../injection_container.dart' as di;
import '../bloc/analysis/analysis_bloc.dart';
import '../bloc/analysis/analysis_event.dart';
import '../bloc/analysis/analysis_state.dart';
import 'comparative_analysis_screen.dart';
import 'weekly_trend_analysis_screen.dart';

class ExpenseAnalysisScreen extends StatefulWidget {
  const ExpenseAnalysisScreen({super.key});

  @override
  State<ExpenseAnalysisScreen> createState() => _ExpenseAnalysisScreenState();
}

class _ExpenseAnalysisScreenState extends State<ExpenseAnalysisScreen> {
  DateTime _selectedMonth = DateTime.now();
  late AnalysisBloc _analysisBloc;

  @override
  void initState() {
    super.initState();
    _analysisBloc = di.sl<AnalysisBloc>();
    _fetchData();
  }

  void _fetchData() {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _analysisBloc.add(FetchAnalysisData(user.uid, _selectedMonth));
    }
  }

  @override
  void dispose() {
    _analysisBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return BlocProvider.value(
      value: _analysisBloc,
      child: AppCanvasBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            centerTitle: true,
            leading: IconButton(
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: AppColors.textPrimary,
                size: AppDimens.iconM,
              ),
              onPressed: () => Navigator.pop(context),
            ),
            title: Text('Analisis Pengeluaran', style: AppStyles.heading3),
            actions: [
              IconButton(
                tooltip: 'Pilih bulan',
                icon: Icon(
                  Icons.calendar_today_rounded,
                  color: AppColors.textSecondary,
                  size: 19,
                ),
                onPressed: () async {
                  final selected = await showDatePicker(
                    context: context,
                    initialDate: _selectedMonth,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (selected != null && mounted) {
                    setState(() => _selectedMonth = selected);
                    _fetchData();
                  }
                },
              ),
              const SizedBox(width: AppDimens.xs),
            ],
          ),
          body: BlocBuilder<AnalysisBloc, AnalysisState>(
            builder: (context, state) {
              if (state is AnalysisLoading || state is AnalysisInitial) {
                return _buildLoading();
              }

              if (state is AnalysisError) {
                return Center(
                  child: EmptyState(
                    title: 'Gagal memuat analisis',
                    subtitle: state.message,
                    actionLabel: 'Coba lagi',
                    onAction: _fetchData,
                  ),
                );
              }

              if (state is AnalysisLoaded) {
                final hasPrevious = state.previousMonthTotal > 0;
                final monthLabel = DateFormat(
                  'MMMM yyyy',
                  'id_ID',
                ).format(state.currentMonth);
                final diff = state.currentMonthTotal - state.previousMonthTotal;
                final isHigher = diff > 0;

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
                          verticalOffset: 10.0,
                          curve: AppDimens.motionCurve,
                          child: FadeInAnimation(
                            curve: AppDimens.motionCurve,
                            child: widget,
                          ),
                        ),
                        children: [
                          _buildHeroSummary(state, monthLabel),
                          const SizedBox(height: AppDimens.lg),
                          if (state.topCategories.isNotEmpty) ...[
                            _buildCategoryDistribution(state.topCategories),
                            const SizedBox(height: AppDimens.lg),
                          ],
                          FintechSectionHeader(
                            title: 'Analisis Tren',
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildQuickChip(
                                  label: 'Banding',
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      AppMotion.route(
                                        BlocProvider.value(
                                          value: _analysisBloc,
                                          child:
                                              const ComparativeAnalysisScreen(),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(width: AppDimens.sm),
                                _buildQuickChip(
                                  label: 'Mingguan',
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      AppMotion.route(
                                        BlocProvider.value(
                                          value: _analysisBloc,
                                          child:
                                              const WeeklyTrendAnalysisScreen(),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppDimens.s12),
                          FintechSummaryStrip(
                            items: [
                              FintechSummaryItem(
                                label: 'Bulan Ini',
                                value: AppHelpers.formatCurrencyIdr(
                                  state.currentMonthTotal,
                                ),
                                icon: Icons.trending_up_rounded,
                                accentColor: AppColors.negative,
                                valueColor: AppColors.negative,
                              ),
                              FintechSummaryItem(
                                label: 'Bulan Lalu',
                                value: AppHelpers.formatCurrencyIdr(
                                  state.previousMonthTotal,
                                ),
                                icon: Icons.history_rounded,
                                accentColor: AppColors.info,
                              ),
                              FintechSummaryItem(
                                label: 'Rata/Hari',
                                value: AppHelpers.formatCurrencyIdr(
                                  state.averagePerDay,
                                ),
                                icon: Icons.today_rounded,
                                accentColor: AppColors.warning,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppDimens.s12),
                          FintechCard(
                            padding: const EdgeInsets.all(AppDimens.md),
                            borderColor: hasPrevious
                                ? (isHigher
                                          ? AppColors.negative
                                          : AppColors.positive)
                                      .withValues(alpha: 0.35)
                                : AppColors.hairline,
                            child: Row(
                              children: [
                                FintechIconBadge(
                                  icon: hasPrevious
                                      ? (isHigher
                                            ? Icons.arrow_upward_rounded
                                            : Icons.arrow_downward_rounded)
                                      : Icons.info_outline_rounded,
                                  color: hasPrevious
                                      ? (isHigher
                                            ? AppColors.negative
                                            : AppColors.positive)
                                      : AppColors.textSecondary,
                                  size: 40,
                                  iconSize: 20,
                                ),
                                const SizedBox(width: AppDimens.s12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Perbandingan Bulan Lalu',
                                        style: AppStyles.caption,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        hasPrevious
                                            ? '${state.comparisonPercentage > 0 ? '+' : ''}${state.comparisonPercentage.toStringAsFixed(1)}% (${diff >= 0 ? '+' : ''}${AppHelpers.formatCurrencyIdr(diff)})'
                                            : 'Belum ada data pembanding bulan lalu',
                                        style: AppStyles.figureCompact.copyWith(
                                          color: hasPrevious
                                              ? (isHigher
                                                    ? AppColors.negative
                                                    : AppColors.positive)
                                              : AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppDimens.lg),
                          _buildInsightCard(state, hasPrevious),
                          if (state.topSubCategories.isNotEmpty &&
                              state.topCategories.isNotEmpty) ...[
                            const SizedBox(height: AppDimens.lg),
                            FintechSectionHeader(
                              title:
                                  'Detail (${state.topCategories.first.categoryName})',
                            ),
                            const SizedBox(height: AppDimens.s12),
                            FintechCard(
                              padding: EdgeInsets.zero,
                              child: Column(
                                children: state.topSubCategories.asMap().entries.map((
                                  entry,
                                ) {
                                  final idx = entry.key;
                                  final subcat = entry.value;
                                  final isLast =
                                      idx == state.topSubCategories.length - 1;
                                  final ratio = subcat.percentage.clamp(
                                    0.0,
                                    1.0,
                                  );
                                  return Column(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.all(
                                          AppDimens.md,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    subcat.name,
                                                    style: AppStyles.bodyMedium,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                const SizedBox(
                                                  width: AppDimens.sm,
                                                ),
                                                Text(
                                                  AppHelpers.formatCurrencyIdr(
                                                    subcat.totalAmount,
                                                  ),
                                                  style:
                                                      AppStyles.figureCompact,
                                                ),
                                              ],
                                            ),
                                            const SizedBox(
                                              height: AppDimens.sm,
                                            ),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: FintechProgressBar(
                                                    progress: ratio,
                                                    color: AppColors.primary,
                                                    height: 6,
                                                  ),
                                                ),
                                                const SizedBox(
                                                  width: AppDimens.s12,
                                                ),
                                                Text(
                                                  '${(ratio * 100).toStringAsFixed(0)}%',
                                                  style: AppStyles.percentMono
                                                      .copyWith(
                                                        color: AppColors
                                                            .textSecondary,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (!isLast)
                                        Divider(
                                          height: 1,
                                          color: AppColors.hairline,
                                          indent: AppDimens.md,
                                          endIndent: AppDimens.md,
                                        ),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                          const SizedBox(height: AppDimens.lg),
                          CuanBannerAdWidget(
                            adUnitId: AdService.statisticsBannerAdUnitId,
                            showCloseButton: true,
                          ),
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
      ),
    );
  }

  Widget _buildHeroSummary(AnalysisLoaded state, String monthLabel) {
    final hasCategories = state.topCategories.isNotEmpty;
    return FintechCard(
      padding: const EdgeInsets.all(AppDimens.s20),
      gradient: AppColors.cardTonalGradient,
      child: Column(
        children: [
          SizedBox(
            width: 196,
            height: 196,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (hasCategories)
                  PieChart(
                    PieChartData(
                      borderData: FlBorderData(show: false),
                      sectionsSpace: state.topCategories.length > 1 ? 3 : 0,
                      centerSpaceRadius: 68,
                      sections: state.topCategories.asMap().entries.map((
                        entry,
                      ) {
                        final color =
                            AppColors.categoryPalette[entry.key %
                                AppColors.categoryPalette.length];
                        return PieChartSectionData(
                          color: color,
                          value: entry.value.totalAmount,
                          title: '',
                          radius: 22,
                        );
                      }).toList(),
                    ),
                  )
                else
                  Container(
                    width: 170,
                    height: 170,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.surfaceElevated,
                        width: 18,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'TOTAL',
                        style: AppStyles.caption.copyWith(
                          letterSpacing: 1.1,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          AppHelpers.formatCurrencyIdr(state.currentMonthTotal),
                          style: AppStyles.figureMedium.copyWith(fontSize: 17),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        monthLabel,
                        style: AppStyles.caption.copyWith(
                          color: AppColors.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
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

  Widget _buildCategoryDistribution(List<CategoryAnalysis> categories) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FintechSectionHeader(title: 'Kategori Pengeluaran Utama'),
        const SizedBox(height: AppDimens.s12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: categories.asMap().entries.map((entry) {
            final color = AppColors
                .categoryPalette[entry.key % AppColors.categoryPalette.length];
            final cat = entry.value;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                border: Border.all(color: color.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${cat.categoryName}: ${cat.percentage.toStringAsFixed(0)}%',
                    style: AppStyles.caption.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildQuickChip({required String label, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.emeraldTint,
          borderRadius: BorderRadius.circular(AppDimens.radiusPill),
          border: Border.all(color: AppColors.emeraldBorder),
        ),
        child: Text(
          label,
          style: AppStyles.caption.copyWith(
            color: AppColors.emeraldBright,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildInsightCard(AnalysisLoaded state, bool hasPrevious) {
    final String bodyText = !hasPrevious && state.currentMonthTotal > 0
        ? 'Total pengeluaran bulan ini ${AppHelpers.formatCurrencyIdr(state.currentMonthTotal)} dengan kategori terbesar ${state.topCategories.isNotEmpty ? state.topCategories.first.categoryName : 'Lainnya'}. Data pembanding bulan lalu belum tersedia.'
        : state.insightText;
    final String highlight = !hasPrevious && state.currentMonthTotal > 0
        ? ''
        : state.insightHighlightText;

    return FintechCard(
      gradient: AppColors.aiAccentGradient,
      borderColor: AppColors.emeraldBorder,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FintechIconBadge(
            icon: Icons.lightbulb_outline_rounded,
            color: AppColors.emeraldBright,
            size: 40,
            iconSize: 20,
          ),
          const SizedBox(width: AppDimens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Insight Keuangan', style: AppStyles.bodyMedium),
                const SizedBox(height: 4),
                Text(
                  highlight.isNotEmpty ? '$bodyText ($highlight)' : bodyText,
                  style: AppStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoading() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimens.screenHorizontal),
      child: AppShimmer(
        child: Column(
          children: [
            AppShimmer.rectangular(
              height: 230,
              borderRadius: AppDimens.radiusCard,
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
              height: 110,
              borderRadius: AppDimens.radiusCard,
            ),
          ],
        ),
      ),
    );
  }
}
