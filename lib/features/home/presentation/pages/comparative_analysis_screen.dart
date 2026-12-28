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
import '../../../transaction/presentation/pages/transaction_detail_screen.dart';
import '../bloc/analysis/analysis_bloc.dart';
import '../bloc/analysis/analysis_state.dart';

class ComparativeAnalysisScreen extends StatelessWidget {
  const ComparativeAnalysisScreen({super.key});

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
              title: Text('Analisis Perbandingan', style: AppStyles.heading3),
              centerTitle: true,
            ),
            body: _buildLoading(),
          );
        }

        if (state is AnalysisLoaded) {
          final currentMonthStr = DateFormat(
            'MMM yyyy',
            'id_ID',
          ).format(state.currentMonth);
          final prevMonth = DateTime(
            state.currentMonth.year,
            state.currentMonth.month - 1,
          );
          final prevMonthStr = DateFormat(
            'MMM yyyy',
            'id_ID',
          ).format(prevMonth);

          final bool hasPrevious = state.previousMonthTotal > 0;
          final double delta =
              state.currentMonthTotal - state.previousMonthTotal;
          final bool isIncrease = delta > 0;
          final double? validPercent = hasPrevious
              ? ((delta / state.previousMonthTotal) * 100)
              : null;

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
                title: Text('Analisis Perbandingan', style: AppStyles.heading3),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(
                      right: AppDimens.screenHorizontal,
                    ),
                    child: Center(
                      child: FintechStatusBadge(
                        label: currentMonthStr,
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
                        curve: AppDimens.motionCurve,
                        child: FadeInAnimation(
                          curve: AppDimens.motionCurve,
                          child: widget,
                        ),
                      ),
                      children: [
                        FintechSummaryStrip(
                          items: [
                            FintechSummaryItem(
                              label: 'Bulan Ini ($currentMonthStr)',
                              value: AppHelpers.formatCurrencyIdr(
                                state.currentMonthTotal,
                              ),
                              icon: Icons.calendar_today_rounded,
                              accentColor: AppColors.primary,
                            ),
                            FintechSummaryItem(
                              label: 'Bulan Lalu ($prevMonthStr)',
                              value: AppHelpers.formatCurrencyIdr(
                                state.previousMonthTotal,
                              ),
                              icon: Icons.history_rounded,
                              accentColor: AppColors.textSecondary,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppDimens.md),
                        _buildComparisonBanner(
                          hasPrevious: hasPrevious,
                          delta: delta,
                          validPercent: validPercent,
                          isIncrease: isIncrease,
                        ),
                        const SizedBox(height: AppDimens.lg),
                        _buildTrendChart(state, prevMonth),
                        const SizedBox(height: AppDimens.lg),
                        const FintechSectionHeader(title: 'Transaksi Terbesar'),
                        const SizedBox(height: AppDimens.s12),
                        if (state.topTransactions.isEmpty)
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSection,
                              borderRadius: BorderRadius.circular(
                                AppDimens.radiusXL,
                              ),
                            ),
                            child: const EmptyState(
                              title: 'Belum ada transaksi',
                              subtitle:
                                  'Belum ada pengeluaran tercatat pada bulan ini.',
                              padding: EdgeInsets.symmetric(
                                vertical: AppDimens.md,
                              ),
                            ),
                          )
                        else
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSection,
                              borderRadius: BorderRadius.circular(
                                AppDimens.radiusXL,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppDimens.radiusXL,
                              ),
                              child: Column(
                                children: state.topTransactions.asMap().entries.map((
                                  entry,
                                ) {
                                  final idx = entry.key;
                                  final t = entry.value;
                                  final isLast =
                                      idx == state.topTransactions.length - 1;
                                  return Column(
                                    children: [
                                      Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              AppMotion.route(
                                                TransactionDetailScreen(
                                                  transaction: t,
                                                ),
                                              ),
                                            );
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: AppDimens.md,
                                              vertical: AppDimens.s12,
                                            ),
                                            child: Row(
                                              children: [
                                                FintechIconBadge(
                                                  icon: _getIconForCategory(
                                                    t.categoryName ?? '',
                                                  ),
                                                  color: AppColors.negative,
                                                  size: 40,
                                                  iconSize: 19,
                                                  isCircle: true,
                                                ),
                                                const SizedBox(
                                                  width: AppDimens.s12,
                                                ),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        t.title.isEmpty
                                                            ? 'Pengeluaran'
                                                            : t.title,
                                                        style: AppStyles
                                                            .bodyMedium,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        '${t.categoryName ?? 'Lainnya'} · ${DateFormat('dd MMM yyyy', 'id_ID').format(t.date)}',
                                                        style:
                                                            AppStyles.caption,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(
                                                  width: AppDimens.sm,
                                                ),
                                                Text(
                                                  '-${AppHelpers.formatCurrencyIdr(t.amount)}',
                                                  style: AppStyles.figureCompact
                                                      .copyWith(
                                                        color:
                                                            AppColors.negative,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (!isLast)
                                        const FintechHairlineDivider(
                                          indent: 68,
                                        ),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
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
              subtitle: 'Tidak dapat memuat perbandingan periode saat ini.',
            ),
          ),
        );
      },
    );
  }

  Widget _buildComparisonBanner({
    required bool hasPrevious,
    required double delta,
    required double? validPercent,
    required bool isIncrease,
  }) {
    if (!hasPrevious) {
      return FintechCard(
        child: Row(
          children: [
            FintechIconBadge(
              icon: Icons.info_outline_rounded,
              color: AppColors.textSecondary,
              size: 42,
              iconSize: 20,
            ),
            const SizedBox(width: AppDimens.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Perbandingan Belum Tersedia',
                    style: AppStyles.bodyMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tidak ada data pengeluaran di bulan sebelumnya untuk menghitung persentase perubahan.',
                    style: AppStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final Color accent = delta == 0
        ? AppColors.info
        : (isIncrease ? AppColors.negative : AppColors.positive);
    final IconData icon = delta == 0
        ? Icons.horizontal_rule_rounded
        : (isIncrease
              ? Icons.trending_up_rounded
              : Icons.trending_down_rounded);
    final String sign = delta > 0 ? '+' : '';

    return FintechCard(
      borderColor: accent.withValues(alpha: 0.38),
      gradient: LinearGradient(
        colors: [accent.withValues(alpha: 0.14), AppColors.surfaceCard],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FintechIconBadge(icon: icon, color: accent, size: 42, iconSize: 20),
          const SizedBox(width: AppDimens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Perubahan Periode', style: AppStyles.bodyMedium),
                    const SizedBox(width: AppDimens.sm),
                    FintechStatusBadge(
                      label: '$sign${validPercent!.toStringAsFixed(1)}%',
                      color: accent,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  delta == 0
                      ? 'Pengeluaran bulan ini sama persis dengan bulan lalu.'
                      : 'Selisih $sign${AppHelpers.formatCurrencyIdr(delta)} (${isIncrease ? 'lebih tinggi' : 'lebih hemat'} dibanding bulan lalu).',
                  style: AppStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrendChart(AnalysisLoaded state, DateTime prevMonth) {
    final bool hasW5 =
        state.currentMonthWeeklyTotals.length > 4 &&
        state.previousMonthWeeklyTotals.length > 4 &&
        (state.currentMonthWeeklyTotals[4] > 0 ||
            state.previousMonthWeeklyTotals[4] > 0);
    final int count = hasW5 ? 5 : 4;

    final double maxVal1 = state.currentMonthWeeklyTotals
        .take(count)
        .fold(0.0, (m, v) => v > m ? v : m);
    final double maxVal2 = state.previousMonthWeeklyTotals
        .take(count)
        .fold(0.0, (m, v) => v > m ? v : m);
    final double maxVal = maxVal1 > maxVal2 ? maxVal1 : maxVal2;

    return FintechCard(
      padding: const EdgeInsets.all(AppDimens.s20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Perbandingan Mingguan', style: AppStyles.cardTitle),
              Row(
                children: [
                  _buildLegendDot(
                    DateFormat('MMM', 'id_ID').format(state.currentMonth),
                    AppColors.primary,
                  ),
                  const SizedBox(width: AppDimens.s12),
                  _buildLegendDot(
                    DateFormat('MMM', 'id_ID').format(prevMonth),
                    AppColors.textMuted,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppDimens.lg),
          if (maxVal <= 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppDimens.lg),
              child: Center(
                child: Text(
                  'Belum ada data untuk dibandingkan.',
                  style: AppStyles.caption,
                ),
              ),
            )
          else
            SizedBox(
              height: 170,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(count, (index) {
                  final valCurrent = state.currentMonthWeeklyTotals[index];
                  final valPrev = state.previousMonthWeeklyTotals[index];
                  final hCurrent = (valCurrent / maxVal) * 130.0;
                  final hPrev = (valPrev / maxVal) * 130.0;

                  return Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            width: 14,
                            height: valCurrent > 0
                                ? hCurrent.clamp(6.0, 130.0)
                                : 3.0,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            width: 14,
                            height: valPrev > 0 ? hPrev.clamp(6.0, 130.0) : 3.0,
                            decoration: BoxDecoration(
                              color: AppColors.textMuted.withValues(
                                alpha: 0.45,
                              ),
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimens.sm),
                      Text('W${index + 1}', style: AppStyles.caption),
                    ],
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLegendDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppStyles.caption.copyWith(
            color: AppColors.textSecondary,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _buildLoading() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimens.screenHorizontal),
      child: AppShimmer(
        child: Column(
          children: [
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
            const SizedBox(height: AppDimens.md),
            AppShimmer.rectangular(
              height: 92,
              borderRadius: AppDimens.radiusCard,
            ),
            const SizedBox(height: AppDimens.lg),
            AppShimmer.rectangular(
              height: 220,
              borderRadius: AppDimens.radiusCard,
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIconForCategory(String categoryName) {
    final name = categoryName.toLowerCase();
    if (name.contains('makan')) return Icons.restaurant_rounded;
    if (name.contains('transport')) return Icons.directions_car_rounded;
    if (name.contains('belanja')) return Icons.shopping_cart_rounded;
    return Icons.receipt_long_rounded;
  }
}
