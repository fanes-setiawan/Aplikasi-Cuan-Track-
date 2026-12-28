// ignore_for_file: use_build_context_synchronously

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/app_shimmer.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../../injection_container.dart' as di;
import '../../domain/entities/budget_entity.dart';
import '../bloc/budget_bloc.dart';
import '../bloc/budget_event.dart';
import '../bloc/budget_state.dart';
import '../bloc/edit_budget_bloc.dart';
import 'add_budget_screen.dart';
import 'edit_budget_screen.dart';

class BudgetScreen extends StatefulWidget {
  final bool autoLoad;

  const BudgetScreen({super.key, this.autoLoad = true});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  String _userId = '';

  @override
  void initState() {
    super.initState();
    if (widget.autoLoad) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        _userId = user.uid;
        context.read<BudgetBloc>().add(LoadBudgets(_userId));
      }
    }
  }

  Future<void> _onRefresh() async {
    if (_userId.isEmpty) return;
    context.read<BudgetBloc>().add(LoadBudgets(_userId));
  }

  String _formatCurrency(double amount) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(amount);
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
          title: Text('Anggaran', style: AppStyles.heading2),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: AppDimens.md),
              child: Center(
                child: AppInteractiveScale(
                  enableHaptics: true,
                  onTap: () {
                    Navigator.push(
                      context,
                      AppMotion.route(const AddBudgetScreen()),
                    );
                  },
                  child: Tooltip(
                    message: 'Tambah Anggaran',
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.isLight
                            ? AppColors.emeraldMuted
                            : AppColors.emeraldTint,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.emeraldBorder,
                          width: 1,
                        ),
                      ),
                      child: Icon(
                        Icons.add_rounded,
                        color: AppColors.primary,
                        size: 21,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: BlocBuilder<BudgetBloc, BudgetState>(
          builder: (context, state) {
            if (state is BudgetLoading || state is BudgetInitial) {
              return _buildBudgetShimmer();
            }

            if (state is BudgetError) {
              return Center(
                child: EmptyState(
                  title: 'Gagal memuat anggaran',
                  subtitle: state.message,
                  actionLabel: 'Coba lagi',
                  onAction: _onRefresh,
                ),
              );
            }

            if (state is BudgetLoaded) {
              final double rawRatio = state.totalBudget > 0
                  ? state.totalSpent / state.totalBudget
                  : 0.0;
              final int totalPercent = (rawRatio * 100).round();
              final double remaining = state.totalBudget - state.totalSpent;
              final bool isOverTotal = remaining < 0;
              final Color statusColor = isOverTotal || totalPercent >= 90
                  ? AppColors.negative
                  : (totalPercent >= 80
                        ? AppColors.warning
                        : AppColors.primary);
              final String statusLabel = isOverTotal
                  ? 'Melebihi batas'
                  : (totalPercent >= 80 ? 'Mendekati batas' : 'Aman');

              return RefreshIndicator(
                color: AppColors.primary,
                backgroundColor: AppColors.surfaceCard,
                onRefresh: _onRefresh,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppDimens.screenHorizontal,
                    AppDimens.sm,
                    AppDimens.screenHorizontal,
                    AppDimens.xl * 2,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (state.budgets.isNotEmpty) ...[
                        _buildHeroOverviewCard(
                          state: state,
                          rawRatio: rawRatio,
                          totalPercent: totalPercent,
                          remaining: remaining,
                          statusColor: statusColor,
                          statusLabel: statusLabel,
                        ),
                        const SizedBox(height: AppDimens.md),
                        FintechSummaryStrip(
                          items: [
                            FintechSummaryItem(
                              label: 'Anggaran',
                              value: _formatCurrency(state.totalBudget),
                              icon: Icons.account_balance_wallet_outlined,
                              accentColor: AppColors.primary,
                            ),
                            FintechSummaryItem(
                              label: 'Terpakai',
                              value: _formatCurrency(state.totalSpent),
                              icon: Icons.arrow_downward_rounded,
                              accentColor: statusColor,
                              valueColor: statusColor,
                            ),
                            FintechSummaryItem(
                              label: isOverTotal ? 'Melebihi' : 'Sisa',
                              value: _formatCurrency(remaining.abs()),
                              icon: isOverTotal
                                  ? Icons.warning_amber_rounded
                                  : Icons.savings_outlined,
                              accentColor: isOverTotal
                                  ? AppColors.negative
                                  : AppColors.info,
                              valueColor: isOverTotal
                                  ? AppColors.negative
                                  : AppColors.textPrimary,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppDimens.lg),
                      ],
                      FintechSectionHeader(
                        title: 'Kategori Anggaran',
                        actionLabel: state.budgets.isNotEmpty ? 'Tambah' : null,
                        onActionTap: state.budgets.isNotEmpty
                            ? () {
                                Navigator.push(
                                  context,
                                  AppMotion.route(const AddBudgetScreen()),
                                );
                              }
                            : null,
                      ),
                      const SizedBox(height: AppDimens.s12),
                      if (state.budgets.isEmpty)
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSection,
                            borderRadius: BorderRadius.circular(
                              AppDimens.radiusXL,
                            ),
                          ),
                          child: EmptyState(
                            title: 'Belum ada anggaran',
                            subtitle:
                                'Buat batas anggaran untuk memantau pengeluaran per kategori secara real-time.',
                            actionLabel: 'Buat Anggaran Baru',
                            onAction: () {
                              Navigator.push(
                                context,
                                AppMotion.route(const AddBudgetScreen()),
                              );
                            },
                          ),
                        )
                      else ...[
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
                              children: state.budgets.asMap().entries.map((
                                entry,
                              ) {
                                final idx = entry.key;
                                final budget = entry.value;
                                final isLast = idx == state.budgets.length - 1;
                                final spent =
                                    state.spentAmounts[budget.id] ?? 0.0;
                                final rawProgress = budget.amount > 0
                                    ? spent / budget.amount
                                    : 0.0;
                                final int percent = (rawProgress * 100).round();
                                final bool isExceeded =
                                    budget.amount > 0 && spent > budget.amount;
                                final bool isWarning =
                                    !isExceeded && percent >= 80;
                                final Color progressColor = isExceeded
                                    ? AppColors.negative
                                    : (isWarning
                                          ? AppColors.warning
                                          : AppColors.primary);
                                final String badgeText = isExceeded
                                    ? 'Melebihi batas'
                                    : (isWarning ? 'Mendekati batas' : 'Aman');

                                return Column(
                                  children: [
                                    _buildBudgetItem(
                                      budget: budget,
                                      spent: spent,
                                      rawProgress: rawProgress,
                                      percent: percent,
                                      progressColor: progressColor,
                                      statusText: badgeText,
                                    ),
                                    if (!isLast)
                                      const FintechHairlineDivider(indent: 68),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppDimens.md),
                        _buildInsightBanner(remaining: remaining),
                      ],
                    ],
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

  Widget _buildHeroOverviewCard({
    required BudgetLoaded state,
    required double rawRatio,
    required int totalPercent,
    required double remaining,
    required Color statusColor,
    required String statusLabel,
  }) {
    final isOver = remaining < 0;
    return FintechHeroCard(
      padding: const EdgeInsets.all(AppDimens.s20),
      gradient: AppColors.isLight
          ? AppColors.heroBalanceGradient
          : AppColors.cardTonalGradient,
      child: Row(
        children: [
          FintechCircularGauge(
            progress: rawRatio.clamp(0.0, 1.0),
            centerLabel: '$totalPercent%',
            activeColor: statusColor,
            size: 104,
            strokeWidth: 10,
          ),
          const SizedBox(width: AppDimens.s20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FintechStatusBadge(label: statusLabel, color: statusColor),
                const SizedBox(height: AppDimens.sm),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _formatCurrency(state.totalSpent),
                    style: AppStyles.figureLarge.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'dari ${_formatCurrency(state.totalBudget)} bulan ini',
                  style: AppStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  isOver
                      ? 'Melebihi ${_formatCurrency(remaining.abs())}'
                      : 'Sisa ${_formatCurrency(remaining)}',
                  style: AppStyles.metaMono.copyWith(
                    fontSize: 11.5,
                    color: isOver ? AppColors.negative : AppColors.positive,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetItem({
    required BudgetEntity budget,
    required double spent,
    required double rawProgress,
    required int percent,
    required Color progressColor,
    required String statusText,
  }) {
    final catColor = _getColorForCategory(budget.categoryName);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openEditBudget(budget),
        child: Padding(
          padding: const EdgeInsets.all(AppDimens.md),
          child: Column(
            children: [
              Row(
                children: [
                  FintechIconBadge(
                    icon: _getIconForCategory(budget.categoryName),
                    color: catColor,
                    size: 42,
                    iconSize: 20,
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
                                budget.categoryName,
                                style: AppStyles.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            FintechStatusBadge(
                              label: statusText,
                              color: progressColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_formatCurrency(spent)} / ${_formatCurrency(budget.amount)} · ${budget.period}',
                          style: AppStyles.metaMono.copyWith(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: AppColors.textMuted,
                      size: 19,
                    ),
                    color: AppColors.surfaceElevated,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppDimens.radiusM),
                      side: BorderSide(color: AppColors.hairline),
                    ),
                    onSelected: (value) {
                      if (value == 'edit') {
                        _openEditBudget(budget);
                      } else if (value == 'delete') {
                        _showDeleteConfirmationDialog(context, budget);
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: AppDimens.s12),
                            Text('Ubah', style: AppStyles.bodyText),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: AppColors.negative,
                            ),
                            const SizedBox(width: AppDimens.s12),
                            Text(
                              'Hapus',
                              style: AppStyles.bodyText.copyWith(
                                color: AppColors.negative,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppDimens.s12),
              Row(
                children: [
                  Expanded(
                    child: FintechProgressBar(
                      progress: rawProgress.clamp(0.0, 1.0),
                      color: progressColor,
                      height: 6,
                    ),
                  ),
                  const SizedBox(width: AppDimens.s12),
                  Text(
                    '$percent%',
                    style: AppStyles.percentMono.copyWith(color: progressColor),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInsightBanner({required double remaining}) {
    final bool isOver = remaining < 0;

    return Container(
      padding: const EdgeInsets.all(AppDimens.md),
      decoration: BoxDecoration(
        color: isOver ? AppColors.negativeTint : AppColors.surfaceSection,
        borderRadius: BorderRadius.circular(AppDimens.radiusXL),
      ),
      child: Row(
        children: [
          FintechIconBadge(
            icon: isOver
                ? Icons.warning_amber_rounded
                : Icons.emoji_events_rounded,
            color: isOver ? AppColors.negative : AppColors.warning,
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
                  isOver ? 'Anggaran Terlewati!' : 'Tetap hemat!',
                  style: AppStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isOver
                      ? 'Pengeluaran Anda melebihi total batas sebesar ${_formatCurrency(remaining.abs())} bulan ini.'
                      : 'Sisa anggaran Anda masih ${_formatCurrency(remaining)} bulan ini.',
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

  void _openEditBudget(BudgetEntity budget) {
    Navigator.push(
      context,
      AppMotion.route(
        BlocProvider(
          create: (_) => di.sl<EditBudgetBloc>(),
          child: EditBudgetScreen(budget: budget),
        ),
      ),
    ).then((_) {
      if (mounted) {
        context.read<BudgetBloc>().add(LoadBudgets(budget.userId));
      }
    });
  }

  void _showDeleteConfirmationDialog(
    BuildContext context,
    BudgetEntity budget,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusXL),
            side: BorderSide(color: AppColors.hairline),
          ),
          title: Text('Hapus Anggaran', style: AppStyles.heading3),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Apakah Anda yakin ingin menghapus anggaran ini?',
                style: AppStyles.bodyTextSecondary,
              ),
              const SizedBox(height: AppDimens.md),
              FintechCard(
                color: AppColors.surfaceElevated,
                padding: const EdgeInsets.all(AppDimens.s12),
                radius: AppDimens.radiusM,
                child: Row(
                  children: [
                    FintechIconBadge(
                      icon: _getIconForCategory(budget.categoryName),
                      color: _getColorForCategory(budget.categoryName),
                      size: 38,
                      iconSize: 18,
                    ),
                    const SizedBox(width: AppDimens.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            budget.categoryName,
                            style: AppStyles.bodyMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatCurrency(budget.amount),
                            style: AppStyles.metaMono,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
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
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.negative,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppDimens.radiusM),
                ),
              ),
              onPressed: () {
                Navigator.pop(dialogContext);
                context.read<BudgetBloc>().add(
                  DeleteBudget(budget.userId, budget.id),
                );
              },
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
  }

  IconData _getIconForCategory(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('makan') || lower.contains('minum')) {
      return Icons.restaurant_rounded;
    }
    if (lower.contains('transport')) return Icons.directions_car_rounded;
    if (lower.contains('belanja')) return Icons.shopping_bag_rounded;
    if (lower.contains('hiburan')) return Icons.theater_comedy_rounded;
    if (lower.contains('tagihan') || lower.contains('internet')) {
      return Icons.receipt_long_rounded;
    }
    return Icons.category_rounded;
  }

  Color _getColorForCategory(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('makan') || lower.contains('minum')) {
      return AppColors.primary;
    }
    if (lower.contains('transport')) return AppColors.negative;
    if (lower.contains('belanja')) return AppColors.warning;
    if (lower.contains('hiburan')) return AppColors.purple;
    return AppColors.info;
  }

  Widget _buildBudgetShimmer() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimens.screenHorizontal),
      child: AppShimmer(
        child: Column(
          children: [
            AppShimmer.rectangular(
              height: 140,
              borderRadius: AppDimens.radiusCard,
            ),
            const SizedBox(height: AppDimens.md),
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
            const SizedBox(height: AppDimens.lg),
            ...List.generate(
              3,
              (_) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppShimmer.rectangular(
                  height: 98,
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
