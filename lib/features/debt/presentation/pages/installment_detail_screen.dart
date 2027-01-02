import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../domain/entities/debt_entity.dart';
import '../bloc/debt_bloc.dart';
import '../bloc/debt_event.dart';
import '../bloc/debt_state.dart';
import 'add_debt_screen.dart';

class InstallmentDetailScreen extends StatefulWidget {
  final DebtEntity debt;
  final String userId;

  const InstallmentDetailScreen({
    super.key,
    required this.debt,
    required this.userId,
  });

  @override
  State<InstallmentDetailScreen> createState() =>
      _InstallmentDetailScreenState();
}

class _InstallmentDetailScreenState extends State<InstallmentDetailScreen> {
  final List<String> _months = const [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  void _showToggleStatusDialog(
    BuildContext context,
    DebtEntity debt,
    int index,
    String monthLabel,
    String yearLabel,
    bool currentIsPaid,
  ) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusXL),
            side: BorderSide(color: AppColors.hairline),
          ),
          title: Text(
            'Ubah Status · $monthLabel $yearLabel',
            style: AppStyles.heading3,
          ),
          content: Text(
            currentIsPaid
                ? 'Cicilan $monthLabel $yearLabel (${AppHelpers.formatCurrencyIdr(debt.monthlyPayment)}) sudah lunas. Tandai sebagai BELUM BAYAR?'
                : 'Konfirmasi pembayaran cicilan $monthLabel $yearLabel sebesar ${AppHelpers.formatCurrencyIdr(debt.monthlyPayment)} sebagai LUNAS?',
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
              onPressed: () {
                context.read<DebtBloc>().add(
                  ToggleInstallmentMonth(
                    userId: widget.userId,
                    debtId: debt.id,
                    monthIndex: index,
                    isPaid: !currentIsPaid,
                    monthlyAmount: debt.monthlyPayment,
                  ),
                );
                Navigator.pop(ctx);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: currentIsPaid
                    ? AppColors.negative
                    : AppColors.primary,
                foregroundColor: currentIsPaid
                    ? Colors.white
                    : AppColors.onPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppDimens.radiusM),
                ),
              ),
              child: Text(
                currentIsPaid ? 'Tandai Belum Bayar' : 'Tandai Lunas',
              ),
            ),
          ],
        );
      },
    );
  }

  void _showDeleteConfirmDialog(BuildContext context, DebtEntity debt) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusXL),
            side: BorderSide(color: AppColors.hairline),
          ),
          title: Text('Hapus Catatan', style: AppStyles.heading3),
          content: Text(
            'Apakah Anda yakin ingin menghapus catatan cicilan "${debt.title.isNotEmpty ? debt.title : debt.personName}"?',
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
              onPressed: () {
                context.read<DebtBloc>().add(
                  DeleteDebt(widget.userId, debt.id),
                );
                Navigator.pop(ctx);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.negative,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DebtBloc, DebtState>(
      listener: (context, state) {
        if (state is AddDebtPaymentSuccess) {
          if (state.isPaidOff) {
            AppHelpers.showSnackBar(
              context,
              'Lunas! Cicilan atas nama ${state.debt.personName} telah lunas.',
            );
          } else {
            AppHelpers.showSnackBar(context, 'Berhasil memperbarui cicilan');
          }
        } else if (state is DebtError) {
          AppHelpers.showSnackBar(context, state.message, isError: true);
        }
      },
      builder: (context, state) {
        DebtEntity debt = widget.debt;
        if (state is DebtLoaded) {
          for (final d in state.debts) {
            if (d.id == widget.debt.id) {
              debt = d;
              break;
            }
          }
        }

        final double percent = debt.progressRatio;
        final int progressPercent = (percent * 100).round();
        final double effectiveTotal = debt.effectiveTotalAmount;
        final double effectivePaid = debt.effectivePaidAmount;
        final double totalRemaining = debt.remainingAmount;
        final bool isPaidOff = debt.effectiveIsPaid;
        final Set<int> paidMonthSet = debt.normalizedPaidInstallmentMonths
            .toSet();
        final bool hasDistinctPrincipal =
            debt.hasInstallmentSchedule &&
            debt.amount > 0 &&
            (debt.amount - effectiveTotal).abs() >= 1;

        int firstUnpaidIndex = -1;
        for (int i = 0; i < debt.totalMonths; i++) {
          if (!paidMonthSet.contains(i)) {
            firstUnpaidIndex = i;
            break;
          }
        }

        return AppCanvasBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              surfaceTintColor: Colors.transparent,
              leading: IconButton(
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: AppColors.textPrimary,
                  size: AppDimens.iconM,
                ),
                onPressed: () => Navigator.pop(context),
              ),
              title: Text(
                debt.title.isNotEmpty ? debt.title : debt.personName,
                style: AppStyles.heading3,
              ),
              centerTitle: true,
              actions: [
                PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: AppColors.textPrimary,
                  ),
                  color: AppColors.surfaceElevated,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppDimens.radiusM),
                    side: BorderSide(color: AppColors.hairline),
                  ),
                  onSelected: (value) {
                    if (value == 'edit') {
                      Navigator.push(
                        context,
                        AppMotion.route(AddDebtScreen(debt: debt)),
                      );
                    } else if (value == 'delete') {
                      _showDeleteConfirmDialog(context, debt);
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem<String>(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            color: AppColors.textSecondary,
                            size: 18,
                          ),
                          const SizedBox(width: AppDimens.sm),
                          Text('Edit Catatan', style: AppStyles.bodyText),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.negative,
                            size: 18,
                          ),
                          const SizedBox(width: AppDimens.sm),
                          Text(
                            'Hapus Catatan',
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
            body: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppDimens.screenHorizontal,
                AppDimens.sm,
                AppDimens.screenHorizontal,
                AppDimens.xl * 2,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FintechCard(
                    padding: const EdgeInsets.all(AppDimens.s20),
                    gradient: AppColors.cardTonalGradient,
                    borderColor: isPaidOff
                        ? AppColors.emeraldBorder
                        : AppColors.hairlineStrong,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'PROGRESS PELUNASAN',
                                style: AppStyles.caption.copyWith(
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.9,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: AppDimens.sm),
                            FintechStatusBadge(
                              label: isPaidOff ? 'Lunas' : '$progressPercent%',
                              color: isPaidOff
                                  ? AppColors.positive
                                  : AppColors.primary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${debt.paidMonths} dari ${debt.totalMonths} bulan lunas · ${debt.personName}',
                          style: AppStyles.bodyMedium,
                        ),
                        const SizedBox(height: AppDimens.s12),
                        FintechProgressBar(
                          progress: percent,
                          color: isPaidOff
                              ? AppColors.positive
                              : AppColors.primary,
                          height: 8,
                        ),
                        const SizedBox(height: AppDimens.md),
                        Divider(height: 1, color: AppColors.hairline),
                        const SizedBox(height: AppDimens.s12),
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: AppDimens.md,
                            runSpacing: 6,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Cicilan: ${AppHelpers.formatCurrencyIdr(debt.monthlyPayment)} / bln',
                                style: AppStyles.metaMono.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              Text(
                                'Tempo ${DateFormat('dd MMM yyyy', 'id_ID').format(debt.dueDate)}',
                                style: AppStyles.caption.copyWith(
                                  color: isPaidOff
                                      ? AppColors.positive
                                      : AppColors.negative,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (hasDistinctPrincipal) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Pokok tercatat: ${AppHelpers.formatCurrencyIdr(debt.amount)} · Total ${debt.totalMonths}× cicilan: ${AppHelpers.formatCurrencyIdr(effectiveTotal)}',
                            style: AppStyles.caption.copyWith(
                              color: AppColors.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDimens.s12),
                  FintechSummaryStrip(
                    items: [
                      FintechSummaryItem(
                        label: 'Tagihan',
                        value: AppHelpers.formatCurrencyIdr(effectiveTotal),
                        icon: Icons.receipt_long_rounded,
                        accentColor: AppColors.info,
                      ),
                      FintechSummaryItem(
                        label: 'Terbayar',
                        value: AppHelpers.formatCurrencyIdr(effectivePaid),
                        icon: Icons.check_circle_outline_rounded,
                        accentColor: AppColors.positive,
                        valueColor: AppColors.positive,
                      ),
                      FintechSummaryItem(
                        label: 'Sisa',
                        value: AppHelpers.formatCurrencyIdr(totalRemaining),
                        icon: Icons.hourglass_bottom_rounded,
                        accentColor: totalRemaining > 0
                            ? AppColors.negative
                            : AppColors.positive,
                        valueColor: totalRemaining > 0
                            ? AppColors.negative
                            : AppColors.positive,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDimens.lg),
                  FintechSectionHeader(
                    title: 'Rincian Bulanan',
                    trailing: FintechStatusBadge(
                      label: 'Mulai ${debt.effectiveStartDate.year}',
                      color: AppColors.info,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ketuk bulan untuk mencatat atau memperbarui status pembayaran.',
                    style: AppStyles.caption,
                  ),
                  const SizedBox(height: AppDimens.md),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 0.78,
                        ),
                    itemCount: debt.totalMonths,
                    itemBuilder: (context, index) {
                      final startMonth = debt.effectiveStartDate.month;
                      final targetMonthIndex = (startMonth - 1 + index) % 12;
                      final monthLabel = _months[targetMonthIndex];
                      final targetYear =
                          debt.effectiveStartDate.year +
                          (startMonth - 1 + index) ~/ 12;
                      final yearLabel = targetYear.toString();

                      final isPaidMonth = paidMonthSet.contains(index);
                      final isCurrentDue =
                          !isPaidMonth && index == firstUnpaidIndex;

                      return _buildMonthCard(
                        title: monthLabel,
                        year: yearLabel,
                        amount: debt.monthlyPayment,
                        isPaid: isPaidMonth,
                        isCurrentDue: isCurrentDue,
                        onTap: () => _showToggleStatusDialog(
                          context,
                          debt,
                          index,
                          monthLabel,
                          yearLabel,
                          isPaidMonth,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMonthCard({
    required String title,
    required String year,
    required double amount,
    required bool isPaid,
    required bool isCurrentDue,
    required VoidCallback onTap,
  }) {
    final Color accentColor = isPaid
        ? AppColors.positive
        : (isCurrentDue ? AppColors.info : AppColors.textMuted);
    final Color bgColor = isPaid
        ? AppColors.positive.withValues(alpha: 0.12)
        : (isCurrentDue
              ? AppColors.info.withValues(alpha: 0.12)
              : AppColors.surfaceCard);
    final Color borderColor = isPaid
        ? AppColors.positive.withValues(alpha: 0.4)
        : (isCurrentDue ? AppColors.info : AppColors.hairline);
    final String badgeText = isPaid
        ? 'LUNAS'
        : (isCurrentDue ? 'BAYAR' : 'NANTI');

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimens.radiusL),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(AppDimens.radiusL),
          border: Border.all(color: borderColor, width: isCurrentDue ? 1.5 : 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: AppStyles.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    fontSize: 11.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 1),
                Text(
                  year,
                  style: AppStyles.metaMono.copyWith(
                    fontSize: 10,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isPaid ? Icons.check_rounded : Icons.schedule_rounded,
                color: accentColor,
                size: 16,
              ),
            ),
            Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    AppHelpers.formatCurrencyIdr(amount),
                    style: AppStyles.metaMono.copyWith(
                      fontSize: 10.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isCurrentDue
                        ? AppColors.info
                        : accentColor.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                  ),
                  child: Text(
                    badgeText,
                    style: AppStyles.badgeText.copyWith(
                      fontSize: 9,
                      color: isCurrentDue ? Colors.white : accentColor,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
