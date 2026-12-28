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
import '../bloc/analysis/analysis_bloc.dart';
import '../bloc/analysis/analysis_state.dart';

class WeeklyTrendAnalysisScreen extends StatelessWidget {
  const WeeklyTrendAnalysisScreen({super.key});

  String _weekDateRange(DateTime month, int weekIndex) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final startDay = weekIndex * 7 + 1;
    final endDay = ((weekIndex + 1) * 7).clamp(startDay, daysInMonth);
    final monthShort = DateFormat('MMM', 'id_ID').format(month);
    if (startDay == endDay) {
      return '$startDay $monthShort';
    }
    return '$startDay - $endDay $monthShort';
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return BlocBuilder<AnalysisBloc, AnalysisState>(
      builder: (context, state) {
        if (state is AnalysisLoading || state is AnalysisInitial) {
          return Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(
              backgroundColor: AppColors.background,
              elevation: 0,
              leading: IconButton(
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: AppColors.textPrimary,
                  size: AppDimens.iconM,
                ),
                onPressed: () => Navigator.pop(context),
              ),
              title: Text('Analisis Tren Mingguan', style: AppStyles.heading3),
              centerTitle: true,
            ),
            body: _buildLoading(),
          );
        }

        if (state is AnalysisLoaded) {
          final daysInMonth = DateTime(
            state.currentMonth.year,
            state.currentMonth.month + 1,
            0,
          ).day;
          final int weekCount = daysInMonth > 28 ? 5 : 4;
          final weeklyTotals = state.currentMonthWeeklyTotals
              .take(weekCount)
              .toList();
          final maxVal = weeklyTotals.isEmpty
              ? 0.0
              : weeklyTotals.reduce((a, b) => a > b ? a : b);
          final avgWeekly = weekCount > 0
              ? state.currentMonthTotal / weekCount
              : 0.0;
          final monthStr = DateFormat(
            'MMM yyyy',
            'id_ID',
          ).format(state.currentMonth);

          return AppCanvasBackground(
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
                title: Text('Tren Mingguan', style: AppStyles.heading3),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(
                      right: AppDimens.screenHorizontal,
                    ),
                    child: Center(
                      child: FintechStatusBadge(
                        label: monthStr,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              body: AnimationLimiter(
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
                        curve: AppMotion.curveStandard,
                        child: FadeInAnimation(
                          curve: AppMotion.curveStandard,
                          child: widget,
                        ),
                      ),
                      children: [
                        FintechCard(
                          padding: const EdgeInsets.all(AppDimens.s20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Rata-rata Mingguan ($weekCount minggu)',
                                          style: AppStyles.caption,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            AppHelpers.formatCurrencyIdr(
                                              avgWeekly,
                                            ),
                                            style: AppStyles.figureLarge,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: AppDimens.sm),
                                  FintechStatusBadge(
                                    label:
                                        'Total ${AppHelpers.formatCurrencyIdr(state.currentMonthTotal)}',
                                    color: AppColors.primary,
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppDimens.lg),
                              if (maxVal <= 0)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: AppDimens.lg,
                                  ),
                                  child: Center(
                                    child: Text(
                                      'Belum ada pengeluaran di bulan ini.',
                                      style: AppStyles.caption,
                                    ),
                                  ),
                                )
                              else
                                SizedBox(
                                  height: 170,
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: weeklyTotals.asMap().entries.map((
                                      entry,
                                    ) {
                                      final idx = entry.key;
                                      final val = entry.value;
                                      final barHeight = maxVal > 0
                                          ? (val / maxVal) * 130.0
                                          : 0.0;
                                      final isHighest =
                                          val > 0 &&
                                          idx == state.highestSpendingWeekIndex;

                                      return Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          AnimatedContainer(
                                            duration: AppDimens.durationEnter,
                                            width: 30,
                                            height: val > 0
                                                ? barHeight.clamp(8.0, 130.0)
                                                : 4.0,
                                            decoration: BoxDecoration(
                                              gradient: isHighest
                                                  ? LinearGradient(
                                                      colors: [
                                                        AppColors.emeraldBright,
                                                        AppColors.primary,
                                                      ],
                                                      begin:
                                                          Alignment.topCenter,
                                                      end: Alignment
                                                          .bottomCenter,
                                                    )
                                                  : null,
                                              color: isHighest
                                                  ? null
                                                  : (val > 0
                                                        ? AppColors.primary
                                                              .withValues(
                                                                alpha: 0.4,
                                                              )
                                                        : AppColors
                                                              .surfaceElevated),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                          ),
                                          const SizedBox(height: AppDimens.sm),
                                          Text(
                                            'W${idx + 1}',
                                            style: AppStyles.caption.copyWith(
                                              fontWeight: isHighest
                                                  ? FontWeight.w600
                                                  : FontWeight.w400,
                                              color: isHighest
                                                  ? AppColors.emeraldBright
                                                  : AppColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      );
                                    }).toList(),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppDimens.md),
                        FintechSummaryStrip(
                          items: [
                            FintechSummaryItem(
                              label:
                                  'Tertinggi (W${state.highestSpendingWeekIndex + 1})',
                              value: AppHelpers.formatCurrencyIdr(
                                state.highestSpendingWeekAmount,
                              ),
                              icon: Icons.arrow_upward_rounded,
                              accentColor: AppColors.negative,
                              valueColor: AppColors.negative,
                            ),
                            FintechSummaryItem(
                              label:
                                  'Terendah (W${state.lowestSpendingWeekIndex + 1})',
                              value: AppHelpers.formatCurrencyIdr(
                                state.lowestSpendingWeekAmount,
                              ),
                              icon: Icons.arrow_downward_rounded,
                              accentColor: AppColors.positive,
                              valueColor: AppColors.positive,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppDimens.lg),
                        const FintechSectionHeader(title: 'Rincian Mingguan'),
                        const SizedBox(height: AppDimens.s12),
                        ...weeklyTotals.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final amount = entry.value;
                          final isHighest =
                              amount > 0 &&
                              idx == state.highestSpendingWeekIndex;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: FintechCard(
                              borderColor: isHighest
                                  ? AppColors.emeraldBorder
                                  : AppColors.hairline,
                              child: Row(
                                children: [
                                  FintechIconBadge(
                                    icon: Icons.calendar_view_week_rounded,
                                    color: isHighest
                                        ? AppColors.emeraldBright
                                        : AppColors.textSecondary,
                                    size: 40,
                                    iconSize: 19,
                                  ),
                                  const SizedBox(width: AppDimens.s12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Minggu ${idx + 1}',
                                          style: AppStyles.bodyMedium,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _weekDateRange(
                                            state.currentMonth,
                                            idx,
                                          ),
                                          style: AppStyles.caption,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        AppHelpers.formatCurrencyIdr(amount),
                                        style: AppStyles.figureCompact.copyWith(
                                          color: isHighest
                                              ? AppColors.emeraldBright
                                              : AppColors.textPrimary,
                                        ),
                                      ),
                                      if (isHighest) ...[
                                        const SizedBox(height: 3),
                                        FintechStatusBadge(
                                          label: 'Tertinggi',
                                          color: AppColors.emeraldBright,
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(backgroundColor: AppColors.background, elevation: 0),
          body: const Center(
            child: EmptyState(
              title: 'Data tidak tersedia',
              subtitle: 'Tidak dapat memuat tren mingguan saat ini.',
            ),
          ),
        );
      },
    );
  }

  Widget _buildLoading() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimens.screenHorizontal),
      child: AppShimmer(
        child: Column(
          children: [
            AppShimmer.rectangular(
              height: 240,
              borderRadius: AppDimens.radiusCard,
            ),
            const SizedBox(height: AppDimens.md),
            Row(
              children: [
                Expanded(
                  child: AppShimmer.rectangular(
                    height: 88,
                    borderRadius: AppDimens.radiusL,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppShimmer.rectangular(
                    height: 88,
                    borderRadius: AppDimens.radiusL,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimens.lg),
            ...List.generate(
              4,
              (_) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppShimmer.rectangular(
                  height: 70,
                  borderRadius: AppDimens.radiusCard,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
