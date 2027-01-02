// ignore_for_file: deprecated_member_use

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
import '../../domain/entities/debt_entity.dart';
import '../bloc/debt_bloc.dart';
import '../bloc/debt_event.dart';
import '../bloc/debt_state.dart';
import 'add_debt_screen.dart';
import 'installment_detail_screen.dart';

class DebtScreen extends StatefulWidget {
  final bool autoLoad;
  final String? userIdOverride;

  const DebtScreen({super.key, this.autoLoad = true, this.userIdOverride});

  @override
  State<DebtScreen> createState() => _DebtScreenState();
}

class _DebtScreenState extends State<DebtScreen> {
  int _selectedTab = 0; // 0 = Hutang, 1 = Piutang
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
        context.read<DebtBloc>().add(LoadDebts(_userId));
      }
    }
  }

  Future<void> _onRefresh() async {
    if (_userId.isEmpty) return;
    context.read<DebtBloc>().add(LoadDebts(_userId));
  }

  double _safeRemaining(DebtEntity d) => d.remainingAmount;

  void _showAddPaymentDialog(BuildContext context, DebtEntity debt) {
    final remaining = _safeRemaining(debt);
    if (remaining <= 0) return;

    final TextEditingController amountController = TextEditingController();
    if (debt.isInstallment && debt.monthlyPayment > 0) {
      amountController.text = NumberFormat.decimalPattern(
        'id_ID',
      ).format(debt.monthlyPayment.toInt());
    }

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusXL),
            side: BorderSide(color: AppColors.hairline),
          ),
          title: Text(
            debt.isInstallment
                ? 'Bayar Cicilan Bulan ke-${debt.paidMonths + 1}'
                : 'Catat Pembayaran',
            style: AppStyles.heading3,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                debt.isInstallment
                    ? 'Cicilan/bln: ${AppHelpers.formatCurrencyIdr(debt.monthlyPayment)}\nSisa total: ${AppHelpers.formatCurrencyIdr(remaining)}'
                    : 'Sisa belum dibayar: ${AppHelpers.formatCurrencyIdr(remaining)}',
                style: AppStyles.caption.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: AppDimens.md),
              TextFormField(
                controller: amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [CurrencyFormatter()],
                style: AppStyles.figureMedium,
                decoration: const InputDecoration(
                  labelText: 'Nominal Pembayaran',
                  prefixText: 'Rp ',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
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
                  context.read<DebtBloc>().add(
                    AddPaymentToDebt(
                      userId: _userId,
                      debtId: debt.id,
                      amount: amount,
                    ),
                  );
                }
                Navigator.pop(dialogCtx);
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

  void _showDebtOptions(BuildContext context, DebtEntity debt) {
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
              Text(
                'Opsi ${debt.type == 'hutang' ? 'Hutang' : 'Piutang'}',
                style: AppStyles.heading3,
              ),
              const SizedBox(height: AppDimens.sm),
              ListTile(
                leading: Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.info,
                ),
                title: Text('Lihat Detail', style: AppStyles.bodyMedium),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _showDebtDetails(context, debt);
                },
              ),
              if (!debt.effectiveIsPaid && _safeRemaining(debt) > 0)
                ListTile(
                  leading: Icon(
                    Icons.payments_outlined,
                    color: AppColors.primary,
                  ),
                  title: Text('Catat Pembayaran', style: AppStyles.bodyMedium),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _showAddPaymentDialog(context, debt);
                  },
                ),
              ListTile(
                leading: Icon(Icons.edit_outlined, color: AppColors.warning),
                title: Text('Edit Catatan', style: AppStyles.bodyMedium),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  Navigator.push(
                    context,
                    AppMotion.route(AddDebtScreen(debt: debt)),
                  );
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.negative,
                ),
                title: Text(
                  'Hapus Catatan',
                  style: AppStyles.bodyMedium.copyWith(
                    color: AppColors.negative,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _showDeleteConfirmDialog(context, debt);
                },
              ),
              const SizedBox(height: AppDimens.sm),
            ],
          ),
        );
      },
    );
  }

  void _showDebtDetails(BuildContext context, DebtEntity debt) {
    final remaining = _safeRemaining(debt);
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusXL),
            side: BorderSide(color: AppColors.hairline),
          ),
          title: Text('Detail Catatan', style: AppStyles.heading3),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (debt.title.isNotEmpty) _detailRow('Judul', debt.title),
                _detailRow('Nama', debt.personName),
                if (debt.isInstallment) ...[
                  _detailRow('Jenis', 'Cicilan (${debt.totalMonths} Bulan)'),
                  _detailRow(
                    'Cicilan',
                    '${AppHelpers.formatCurrencyIdr(debt.monthlyPayment)} / Bln',
                  ),
                  _detailRow(
                    'Terbayar',
                    '${debt.paidMonths}/${debt.totalMonths} Bulan',
                  ),
                ],
                _detailRow(
                  'Total',
                  AppHelpers.formatCurrencyIdr(debt.effectiveTotalAmount),
                ),
                _detailRow(
                  'Sudah Dibayar',
                  AppHelpers.formatCurrencyIdr(debt.effectivePaidAmount),
                ),
                _detailRow('Sisa', AppHelpers.formatCurrencyIdr(remaining)),
                _detailRow(
                  'Status',
                  debt.effectiveIsPaid ? 'Lunas' : 'Belum Lunas',
                ),
                _detailRow(
                  'Jatuh Tempo',
                  DateFormat('dd MMM yyyy', 'id_ID').format(debt.dueDate),
                ),
                if (debt.description.isNotEmpty)
                  _detailRow('Keterangan', debt.description),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Tutup',
                style: AppStyles.bodyMedium.copyWith(color: AppColors.primary),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 96, child: Text(label, style: AppStyles.caption)),
          Text(': ', style: TextStyle(color: AppColors.textMuted)),
          Expanded(
            child: Text(
              value,
              style: AppStyles.bodyMedium.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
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
            'Apakah Anda yakin ingin menghapus catatan atas nama "${debt.personName}"?',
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
                context.read<DebtBloc>().add(DeleteDebt(_userId, debt.id));
                Navigator.pop(ctx);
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
    return BlocListener<DebtBloc, DebtState>(
      listener: (context, state) {
        if (state is AddDebtPaymentSuccess) {
          if (state.isPaidOff) {
            AppHelpers.showSnackBar(
              context,
              'Hutang/piutang atas nama ${state.debt.personName} telah lunas',
            );
          } else {
            AppHelpers.showSnackBar(context, 'Berhasil mencatat pembayaran');
          }
        } else if (state is DebtError) {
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
            title: Text('Hutang & Piutang', style: AppStyles.heading2),
            centerTitle: false,
          ),
          body: BlocBuilder<DebtBloc, DebtState>(
            builder: (context, state) {
              if (state is DebtLoading || state is DebtInitial) {
                return _buildDebtShimmer();
              }

              if (state is DebtError) {
                return Center(
                  child: EmptyState(
                    title: 'Gagal memuat catatan',
                    subtitle: state.message,
                    actionLabel: 'Coba lagi',
                    onAction: _onRefresh,
                  ),
                );
              }

              if (state is DebtLoaded) {
                final hutangList = state.debts
                    .where((d) => d.type == 'hutang')
                    .toList();
                final piutangList = state.debts
                    .where((d) => d.type == 'piutang')
                    .toList();

                final activeList = _selectedTab == 0 ? hutangList : piutangList;
                final isHutangTab = _selectedTab == 0;

                final totalAmount = activeList.fold(
                  0.0,
                  (sum, d) => sum + d.effectiveTotalAmount,
                );
                final totalPaid = activeList.fold(
                  0.0,
                  (sum, d) => sum + d.effectivePaidAmount,
                );
                final totalRemaining = activeList.fold(
                  0.0,
                  (sum, d) => sum + _safeRemaining(d),
                );
                final double overallProgress = totalAmount > 0
                    ? (totalPaid / totalAmount).clamp(0.0, 1.0)
                    : 0.0;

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
                        FintechSegmentedControl(
                          labels: [
                            'Hutang (${hutangList.length})',
                            'Piutang (${piutangList.length})',
                          ],
                          selectedIndex: _selectedTab,
                          onChanged: (idx) =>
                              setState(() => _selectedTab = idx),
                        ),
                        const SizedBox(height: AppDimens.md),
                        _buildOverviewCard(
                          isHutang: isHutangTab,
                          totalAmount: totalAmount,
                          totalPaid: totalPaid,
                          totalRemaining: totalRemaining,
                          progress: overallProgress,
                        ),
                        const SizedBox(height: AppDimens.lg),
                        FintechSectionHeader(
                          title: isHutangTab
                              ? 'Daftar Hutang'
                              : 'Daftar Piutang',
                          trailing: Text(
                            '${activeList.where((d) => !d.isPaid).length} aktif',
                            style: AppStyles.caption,
                          ),
                        ),
                        const SizedBox(height: AppDimens.s12),
                        if (activeList.isEmpty)
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSection,
                              borderRadius: BorderRadius.circular(
                                AppDimens.radiusXL,
                              ),
                            ),
                            child: EmptyState(
                              title:
                                  'Belum ada catatan ${isHutangTab ? 'hutang' : 'piutang'}',
                              subtitle:
                                  'Catat ${isHutangTab ? 'hutang' : 'piutang'} dan cicilan agar status pelunasan selalu terkontrol.',
                              actionLabel: 'Tambah Catatan',
                              onAction: () {
                                Navigator.push(
                                  context,
                                  AppMotion.route(const AddDebtScreen()),
                                );
                              },
                            ),
                          )
                        else
                          ...activeList.map((debt) => _buildDebtCard(debt)),
                      ],
                    ),
                  ),
                );
              }

              return const SizedBox.shrink();
            },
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
                text: 'Tambah Catatan',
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
                    AppMotion.route(const AddDebtScreen()),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewCard({
    required bool isHutang,
    required double totalAmount,
    required double totalPaid,
    required double totalRemaining,
    required double progress,
  }) {
    final accent = isHutang ? AppColors.negative : AppColors.positive;
    return Column(
      children: [
        FintechHeroCard(
          padding: const EdgeInsets.all(AppDimens.s20),
          gradient: AppColors.isLight
              ? LinearGradient(
                  colors: isHutang
                      ? const [Color(0xFFFEF2F2), Color(0xFFFFFFFF)]
                      : const [Color(0xFFECFDF5), Color(0xFFFFFFFF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : LinearGradient(
                  colors: [
                    accent.withValues(alpha: 0.14),
                    AppColors.surfaceCard,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      isHutang
                          ? 'Sisa Hutang Harus Dibayar'
                          : 'Sisa Piutang Akan Diterima',
                      style: AppStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppDimens.sm),
                  FintechStatusBadge(
                    label: '${(progress * 100).round()}% Lunas',
                    color: AppColors.primary,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  AppHelpers.formatCurrencyIdr(totalRemaining),
                  style: AppStyles.figureHero.copyWith(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
              if (totalAmount > 0) ...[
                const SizedBox(height: AppDimens.s12),
                FintechProgressBar(
                  progress: progress,
                  color: AppColors.primary,
                  height: 6,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppDimens.s12),
        FintechSummaryStrip(
          items: [
            FintechSummaryItem(
              label: isHutang ? 'Total Hutang' : 'Total Piutang',
              value: AppHelpers.formatCurrencyIdr(totalAmount),
              icon: Icons.receipt_long_rounded,
              accentColor: accent,
            ),
            FintechSummaryItem(
              label: 'Dibayar',
              value: AppHelpers.formatCurrencyIdr(totalPaid),
              icon: Icons.check_circle_outline_rounded,
              accentColor: AppColors.positive,
              valueColor: AppColors.positive,
            ),
            FintechSummaryItem(
              label: 'Sisa',
              value: AppHelpers.formatCurrencyIdr(totalRemaining),
              icon: Icons.hourglass_bottom_rounded,
              accentColor: AppColors.warning,
              valueColor: totalRemaining > 0 ? accent : AppColors.textPrimary,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDebtCard(DebtEntity debt) {
    final remaining = _safeRemaining(debt);
    final double progress = debt.progressRatio;
    final int pct = (progress * 100).round();
    final isPaidOff = debt.effectiveIsPaid;
    final isOverdue = !isPaidOff && debt.dueDate.isBefore(DateTime.now());
    final isHutang = debt.type == 'hutang';
    final accent = isHutang ? AppColors.negative : AppColors.positive;
    final statusColor = isPaidOff
        ? AppColors.positive
        : (isOverdue ? AppColors.negative : AppColors.warning);
    final statusLabel = isPaidOff
        ? 'Lunas'
        : (isOverdue ? 'Terlambat' : 'Aktif');
    final dateStr = DateFormat('dd MMM yyyy', 'id_ID').format(debt.dueDate);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppDimens.s12),
      child: FintechCard(
        onTap: () {
          if (debt.isInstallment) {
            Navigator.push(
              context,
              AppMotion.route(
                InstallmentDetailScreen(debt: debt, userId: _userId),
              ),
            );
          } else {
            _showDebtOptions(context, debt);
          }
        },
        borderColor: isOverdue
            ? AppColors.negative.withValues(alpha: 0.45)
            : AppColors.hairline,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                FintechIconBadge(
                  icon: debt.isInstallment
                      ? Icons.event_repeat_rounded
                      : Icons.person_outline_rounded,
                  color: accent,
                  size: 44,
                  iconSize: 21,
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
                              debt.title.isNotEmpty
                                  ? debt.title
                                  : debt.personName,
                              style: AppStyles.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          FintechStatusBadge(
                            label: statusLabel,
                            color: statusColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        debt.title.isNotEmpty
                            ? '${debt.personName} · Tempo $dateStr'
                            : 'Tempo $dateStr',
                        style: AppStyles.caption.copyWith(fontSize: 11.5),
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
                  onPressed: () => _showDebtOptions(context, debt),
                ),
              ],
            ),
            const SizedBox(height: AppDimens.s12),
            Row(
              children: [
                Expanded(
                  child: FintechProgressBar(
                    progress: progress,
                    color: isPaidOff ? AppColors.positive : AppColors.primary,
                    height: 6,
                  ),
                ),
                const SizedBox(width: AppDimens.s12),
                Text(
                  '$pct%',
                  style: AppStyles.percentMono.copyWith(
                    color: isPaidOff ? AppColors.positive : AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimens.s12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sisa',
                        style: AppStyles.caption.copyWith(fontSize: 10.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          AppHelpers.formatCurrencyIdr(remaining),
                          style: AppStyles.figureCompact.copyWith(
                            color: remaining > 0 ? accent : AppColors.positive,
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppDimens.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        debt.isInstallment
                            ? 'Terbayar (${debt.paidMonths}/${debt.totalMonths} bln)'
                            : 'Terbayar',
                        style: AppStyles.caption.copyWith(fontSize: 10.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          AppHelpers.formatCurrencyIdr(
                            debt.effectivePaidAmount,
                          ),
                          style: AppStyles.figureCompact.copyWith(
                            fontSize: 13.5,
                            color: AppColors.positive,
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimens.sm),
            Divider(height: 1, color: AppColors.hairline),
            const SizedBox(height: AppDimens.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    debt.isInstallment ? 'Total Cicilan' : 'Total Tagihan',
                    style: AppStyles.caption.copyWith(fontSize: 11),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppDimens.sm),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      AppHelpers.formatCurrencyIdr(debt.effectiveTotalAmount),
                      style: AppStyles.metaMono.copyWith(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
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

  Widget _buildDebtShimmer() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimens.screenHorizontal),
      child: AppShimmer(
        child: Column(
          children: [
            AppShimmer.rectangular(
              height: 44,
              borderRadius: AppDimens.radiusPill,
            ),
            const SizedBox(height: AppDimens.md),
            AppShimmer.rectangular(
              height: 118,
              borderRadius: AppDimens.radiusCard,
            ),
            const SizedBox(height: 10),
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
                padding: const EdgeInsets.only(bottom: AppDimens.s12),
                child: AppShimmer.rectangular(
                  height: 126,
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
