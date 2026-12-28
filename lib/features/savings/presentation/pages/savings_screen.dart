// ignore_for_file: deprecated_member_use

import 'dart:math';
import 'package:confetti/confetti.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/app_shimmer.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../../core/widgets/ledger_indicator.dart';
import '../../domain/entities/savings_goal_entity.dart';
import '../../domain/entities/savings_history_entity.dart';
import '../bloc/savings_bloc.dart';
import '../bloc/savings_category_bloc.dart';
import '../bloc/savings_category_event.dart';
import '../bloc/savings_event.dart';
import '../bloc/savings_state.dart';
import '../widgets/add_savings_category_sheet.dart';
import 'add_savings_goal_screen.dart';

class SavingsScreen extends StatefulWidget {
  final bool autoLoad;
  final String? userIdOverride;

  const SavingsScreen({super.key, this.autoLoad = true, this.userIdOverride});

  @override
  State<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends State<SavingsScreen> {
  final _confettiController = ConfettiController(
    duration: const Duration(seconds: 3),
  );
  String _userId = '';

  @override
  void initState() {
    super.initState();
    if (widget.userIdOverride != null) {
      _userId = widget.userIdOverride!;
    }
    if (widget.autoLoad) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        _userId = user.uid;
        context.read<SavingsBloc>().add(LoadSavingsGoals(_userId));
        context.read<SavingsCategoryBloc>().add(LoadSavingsCategories(_userId));
      }
    }
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    if (_userId.isEmpty) return;
    context.read<SavingsBloc>().add(LoadSavingsGoals(_userId));
    context.read<SavingsCategoryBloc>().add(LoadSavingsCategories(_userId));
  }

  Color _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return AppColors.primary;
    try {
      return Color(int.parse(hex));
    } catch (_) {
      return AppColors.primary;
    }
  }

  void _showAddFundsDialog(
    BuildContext context,
    SavingsGoalEntity goal,
    double remaining,
  ) {
    if (remaining <= 0) return;

    final TextEditingController amountController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusXL),
            side: BorderSide(color: AppColors.hairline),
          ),
          title: Text('Setor ke ${goal.title}', style: AppStyles.heading3),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sisa target: ${AppHelpers.formatCurrencyIdr(remaining)}',
                style: AppStyles.caption.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppDimens.md),
              TextFormField(
                controller: amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [CurrencyFormatter()],
                style: AppStyles.figureMedium,
                decoration: const InputDecoration(
                  labelText: 'Nominal Setoran',
                  prefixText: 'Rp ',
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
              onPressed: () {
                final numericAmount = amountController.text.replaceAll(
                  RegExp(r'[^0-9]'),
                  '',
                );
                final amount = double.tryParse(numericAmount) ?? 0;
                if (amount > 0 && _userId.isNotEmpty) {
                  context.read<SavingsBloc>().add(
                    AddFundsToGoal(
                      userId: _userId,
                      goalId: goal.id,
                      amount: amount,
                    ),
                  );
                }
                Navigator.pop(dialogContext);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppDimens.radiusM),
                ),
              ),
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SavingsBloc, SavingsState>(
      listener: (context, state) {
        if (state is AddSavingsFundsSuccess) {
          if (state.isAchieved) {
            _confettiController.play();
            AppHelpers.showSnackBar(
              context,
              'Target "${state.goal.title}" tercapai!',
            );
          } else {
            AppHelpers.showSnackBar(context, 'Berhasil menambahkan tabungan');
          }
        } else if (state is SavingsError) {
          AppHelpers.showSnackBar(context, state.message, isError: true);
        }
      },
      child: AppCanvasBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            leading: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: AppColors.textPrimary,
                size: AppDimens.iconM,
              ),
            ),
            title: Text('Tabungan & Target', style: AppStyles.heading2),
            centerTitle: false,
            actions: [
              TextButton.icon(
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => const AddSavingsCategorySheet(),
                  );
                },
                icon: Icon(
                  Icons.category_outlined,
                  color: AppColors.primary,
                  size: 18,
                ),
                label: Text(
                  'Kategori',
                  style: AppStyles.caption.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppDimens.xs),
            ],
          ),
          body: Stack(
            children: [
              BlocBuilder<SavingsBloc, SavingsState>(
                builder: (context, state) {
                  if (state is SavingsLoading || state is SavingsInitial) {
                    return _buildSavingsShimmer();
                  }

                  if (state is SavingsError) {
                    return Center(
                      child: EmptyState(
                        title: 'Gagal memuat tabungan',
                        subtitle: state.message,
                        actionLabel: 'Coba lagi',
                        onAction: _onRefresh,
                      ),
                    );
                  }

                  if (state is SavingsLoaded) {
                    final totalSavings = state.goals.fold(
                      0.0,
                      (sum, goal) => sum + goal.currentAmount,
                    );
                    final totalTarget = state.goals.fold(
                      0.0,
                      (sum, goal) => sum + goal.targetAmount,
                    );
                    final activeCount = state.goals
                        .where((g) => !g.isAchieved)
                        .length;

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
                          AppDimens.xl,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildTotalCard(totalSavings, totalTarget),
                            if (state.goals.isNotEmpty) ...[
                              const SizedBox(height: AppDimens.lg),
                              _buildPurposeSummary(state.goals),
                            ],
                            const SizedBox(height: AppDimens.lg),
                            FintechSectionHeader(
                              title: 'Target Impian',
                              trailing: FintechStatusBadge(
                                label: '$activeCount Aktif',
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: AppDimens.s12),
                            if (state.goals.isEmpty)
                              Container(
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceSection,
                                  borderRadius: BorderRadius.circular(
                                    AppDimens.radiusXL,
                                  ),
                                ),
                                child: EmptyState(
                                  title: 'Belum ada target tabungan',
                                  subtitle:
                                      'Buat target tabungan untuk memantau progres tujuan finansial Anda.',
                                  actionLabel: 'Tambah Target Baru',
                                  onAction: () {
                                    Navigator.push(
                                      context,
                                      AppMotion.route(
                                        const AddSavingsGoalScreen(),
                                      ),
                                    );
                                  },
                                ),
                              )
                            else
                              ...state.goals.map(
                                (goal) => _buildGoalItem(goal),
                              ),
                            const SizedBox(height: AppDimens.lg),
                            const FintechSectionHeader(
                              title: 'Riwayat Menabung',
                            ),
                            const SizedBox(height: AppDimens.s12),
                            _buildHistoryList(state.history),
                          ],
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
              Align(
                alignment: Alignment.topCenter,
                child: ConfettiWidget(
                  confettiController: _confettiController,
                  blastDirection: pi / 2,
                  maxBlastForce: 5,
                  minBlastForce: 2,
                  emissionFrequency: 0.05,
                  numberOfParticles: 40,
                  gravity: 0.1,
                ),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimens.screenHorizontal,
                AppDimens.sm,
                AppDimens.screenHorizontal,
                AppDimens.md,
              ),
              child: CustomButton(
                text: 'Tambah Target Baru',
                usePill: true,
                height: AppDimens.buttonHeightL,
                gradient: AppColors.primaryButtonGradient,
                icon: Icon(
                  Icons.add_rounded,
                  color: AppColors.onPrimary,
                  size: 20,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    AppMotion.route(const AddSavingsGoalScreen()),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTotalCard(double total, double totalTarget) {
    final remaining = (totalTarget - total).clamp(0.0, double.infinity);
    final double overallProgress = totalTarget > 0
        ? (total / totalTarget).clamp(0.0, 1.0)
        : 0.0;
    final int pct = (overallProgress * 100).round();

    return FintechHeroCard(
      padding: const EdgeInsets.all(AppDimens.s20),
      gradient: AppColors.aiAccentGradient,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FintechIconBadge(
                icon: Icons.savings_rounded,
                color: AppColors.emeraldBright,
                size: 48,
                iconSize: 24,
                isCircle: true,
              ),
              const SizedBox(width: AppDimens.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Tabungan',
                      style: AppStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        AppHelpers.formatCurrencyIdr(total),
                        style: AppStyles.figureHero.copyWith(fontSize: 28),
                      ),
                    ),
                  ],
                ),
              ),
              if (totalTarget > 0)
                FintechStatusBadge(
                  label: '$pct%',
                  color: AppColors.emeraldBright,
                ),
            ],
          ),
          if (totalTarget > 0) ...[
            const SizedBox(height: AppDimens.md),
            FintechProgressBar(
              progress: overallProgress,
              color: AppColors.emeraldBright,
              trackColor: Colors.black.withValues(alpha: 0.28),
              height: 6,
            ),
          ],
          const SizedBox(height: AppDimens.md),
          Divider(height: 1, color: AppColors.hairline),
          const SizedBox(height: AppDimens.s12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total Target', style: AppStyles.caption),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        AppHelpers.formatCurrencyIdr(totalTarget),
                        style: AppStyles.figureCompact,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppDimens.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Sisa Target', style: AppStyles.caption),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        AppHelpers.formatCurrencyIdr(remaining),
                        style: AppStyles.figureCompact.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPurposeSummary(List<SavingsGoalEntity> goals) {
    final Map<String, Map<String, dynamic>> summary = {};
    for (final goal in goals) {
      final name = (goal.categoryName?.isNotEmpty == true)
          ? goal.categoryName!
          : 'Lainnya';
      summary.putIfAbsent(
        name,
        () => {
          'target': 0.0,
          'collected': 0.0,
          'icon': goal.categoryIconName,
          'color': goal.categoryColorHex,
        },
      );
      summary[name]!['target'] =
          (summary[name]!['target'] as double) + goal.targetAmount;
      summary[name]!['collected'] =
          (summary[name]!['collected'] as double) + goal.currentAmount;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FintechSectionHeader(title: 'Ringkasan per Kategori'),
        const SizedBox(height: AppDimens.s12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: summary.entries.map((entry) {
              final target = entry.value['target'] as double;
              final collected = entry.value['collected'] as double;
              final progress = target > 0
                  ? (collected / target).clamp(0.0, 1.0)
                  : 0.0;
              final icon = AppHelpers.getCategoryIcon(
                entry.value['icon'] as String?,
              );
              final color = _parseColor(entry.value['color'] as String?);

              return Container(
                width: 196,
                margin: const EdgeInsets.only(right: 10),
                child: FintechCard(
                  padding: const EdgeInsets.all(AppDimens.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          FintechIconBadge(
                            icon: icon,
                            color: color,
                            size: 32,
                            iconSize: 16,
                          ),
                          const SizedBox(width: AppDimens.sm),
                          Expanded(
                            child: Text(
                              entry.key,
                              style: AppStyles.bodyMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimens.s12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${(progress * 100).round()}%',
                            style: AppStyles.percentMono.copyWith(color: color),
                          ),
                          Flexible(
                            child: Text(
                              AppHelpers.formatCurrencyIdr(target),
                              style: AppStyles.metaMono.copyWith(
                                fontSize: 10.5,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      FintechProgressBar(
                        progress: progress,
                        color: color,
                        height: 5,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Terkumpul: ${AppHelpers.formatCurrencyIdr(collected)}',
                        style: AppStyles.caption.copyWith(fontSize: 10.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildGoalItem(SavingsGoalEntity goal) {
    final double rawProgress = goal.targetAmount > 0
        ? goal.currentAmount / goal.targetAmount
        : 0.0;
    final double clampedProgress = rawProgress.clamp(0.0, 1.0);
    final int pct = (clampedProgress * 100).round();
    final double remaining = (goal.targetAmount - goal.currentAmount).clamp(
      0.0,
      double.infinity,
    );
    final IconData icon = AppHelpers.getCategoryIcon(goal.categoryIconName);
    final Color iconColor = _parseColor(goal.categoryColorHex);
    final Color barColor = goal.isAchieved
        ? AppColors.positive
        : (pct >= 60 ? AppColors.primary : AppColors.warning);

    final dateStr = DateFormat('MMM yyyy', 'id_ID').format(goal.deadline);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppDimens.s12),
      child: FintechCard(
        onTap: () {
          if (!goal.isAchieved) {
            _showAddFundsDialog(context, goal, remaining);
          }
        },
        borderColor: goal.isAchieved
            ? AppColors.emeraldBorder
            : AppColors.hairline,
        child: Column(
          children: [
            Row(
              children: [
                FintechIconBadge(
                  icon: icon,
                  color: iconColor,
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
                              goal.title,
                              style: AppStyles.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          FintechStatusBadge(
                            label: goal.isAchieved ? 'Tercapai' : 'Aktif',
                            color: goal.isAchieved
                                ? AppColors.positive
                                : AppColors.primary,
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${AppHelpers.formatCurrencyIdr(goal.currentAmount)} / ${AppHelpers.formatCurrencyIdr(goal.targetAmount)}',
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
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: AppColors.textMuted,
                    size: 19,
                  ),
                  onPressed: () => _showGoalActions(context, goal, remaining),
                ),
              ],
            ),
            const SizedBox(height: AppDimens.s12),
            Row(
              children: [
                Expanded(
                  child: FintechProgressBar(
                    progress: clampedProgress,
                    color: barColor,
                    height: 7,
                  ),
                ),
                const SizedBox(width: AppDimens.s12),
                Text(
                  '$pct%',
                  style: AppStyles.percentMono.copyWith(color: barColor),
                ),
              ],
            ),
            const SizedBox(height: AppDimens.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  goal.categoryName?.isNotEmpty == true
                      ? '${goal.categoryName} · Target $dateStr'
                      : 'Target $dateStr',
                  style: AppStyles.caption.copyWith(fontSize: 11),
                ),
                Text(
                  goal.isAchieved
                      ? 'Target selesai'
                      : 'Kurang ${AppHelpers.formatCurrencyIdr(remaining)}',
                  style: AppStyles.caption.copyWith(
                    fontSize: 11,
                    color: goal.isAchieved
                        ? AppColors.positive
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showGoalActions(
    BuildContext context,
    SavingsGoalEntity goal,
    double remaining,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimens.radiusXL),
        ),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: AppDimens.s12),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: AppDimens.md),
              if (!goal.isAchieved)
                ListTile(
                  leading: Icon(
                    Icons.add_card_rounded,
                    color: AppColors.primary,
                  ),
                  title: Text('Setor Dana', style: AppStyles.bodyMedium),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _showAddFundsDialog(context, goal, remaining);
                  },
                ),
              ListTile(
                leading: Icon(Icons.edit_outlined, color: AppColors.info),
                title: Text('Edit Target', style: AppStyles.bodyMedium),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  Navigator.push(
                    context,
                    AppMotion.route(AddSavingsGoalScreen(goal: goal)),
                  );
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.negative,
                ),
                title: Text(
                  'Hapus Target',
                  style: AppStyles.bodyMedium.copyWith(
                    color: AppColors.negative,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _showDeleteConfirmation(context, goal);
                },
              ),
              const SizedBox(height: AppDimens.sm),
            ],
          ),
        );
      },
    );
  }

  void _showDeleteConfirmation(BuildContext context, SavingsGoalEntity goal) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimens.radiusXL),
          side: BorderSide(color: AppColors.hairline),
        ),
        title: Text('Hapus Target', style: AppStyles.heading3),
        content: Text(
          'Apakah Anda yakin ingin menghapus target "${goal.title}"?',
          style: AppStyles.bodyTextSecondary,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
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
            ),
            onPressed: () {
              context.read<SavingsBloc>().add(
                DeleteSavingsGoal(_userId, goal.id),
              );
              Navigator.pop(ctx);
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryList(List<SavingsHistoryEntity> history) {
    if (history.isEmpty) {
      return const FintechCard(
        child: EmptyState(
          title: 'Belum ada riwayat setoran',
          subtitle: 'Ketuk salah satu target di atas untuk mulai menabung.',
          padding: EdgeInsets.symmetric(vertical: AppDimens.md),
        ),
      );
    }

    return FintechCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: history.asMap().entries.map((entry) {
          final item = entry.value;
          final isLast = entry.key == history.length - 1;
          final dateStr = DateFormat(
            'dd MMM yyyy, HH:mm',
            'id_ID',
          ).format(item.date);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.md,
                  vertical: AppDimens.s12,
                ),
                child: Row(
                  children: [
                    const LedgerIndicator.income(height: 28),
                    const SizedBox(width: AppDimens.s12),
                    FintechIconBadge(
                      icon: Icons.savings_outlined,
                      color: AppColors.positive,
                      size: 36,
                      iconSize: 17,
                      isCircle: true,
                    ),
                    const SizedBox(width: AppDimens.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Setoran · ${item.goalTitle}',
                            style: AppStyles.bodyMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(dateStr, style: AppStyles.caption),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppDimens.sm),
                    Text(
                      '+${AppHelpers.formatCurrencyIdr(item.amount)}',
                      style: AppStyles.figureCompact.copyWith(
                        color: AppColors.positive,
                      ),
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
    );
  }

  Widget _buildSavingsShimmer() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimens.screenHorizontal),
      child: AppShimmer(
        child: Column(
          children: [
            AppShimmer.rectangular(
              height: 158,
              borderRadius: AppDimens.radiusCard,
            ),
            const SizedBox(height: AppDimens.lg),
            ...List.generate(
              2,
              (_) => Padding(
                padding: const EdgeInsets.only(bottom: AppDimens.s12),
                child: AppShimmer.rectangular(
                  height: 122,
                  borderRadius: AppDimens.radiusCard,
                ),
              ),
            ),
            const SizedBox(height: AppDimens.md),
            ...List.generate(
              2,
              (_) => Padding(
                padding: const EdgeInsets.only(bottom: AppDimens.sm),
                child: AppShimmer.rectangular(
                  height: 64,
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
