import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../home/domain/entities/transaction_entity.dart';
import '../bloc/action/transaction_action_bloc.dart';
import '../bloc/action/transaction_action_event.dart';
import '../bloc/action/transaction_action_state.dart';
import 'add_transaction_screen.dart';

class TransactionDetailScreen extends StatelessWidget {
  final TransactionEntity transaction;

  const TransactionDetailScreen({super.key, required this.transaction});

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusXL),
            side: BorderSide(color: AppColors.hairline),
          ),
          title: Text('Hapus Transaksi', style: AppStyles.heading3),
          content: Text(
            'Apakah Anda yakin ingin menghapus transaksi ini? Data yang dihapus tidak dapat dikembalikan.',
            style: AppStyles.bodyTextSecondary,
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
                context.read<TransactionActionBloc>().add(
                  DeleteTransaction(transaction.id),
                );
              },
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isIncome = transaction.type == 'income';
    final amountColor = isIncome ? AppColors.positive : AppColors.negative;
    final amountPrefix = isIncome ? '+' : '-';
    final formattedAmount = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(transaction.amount);

    return BlocListener<TransactionActionBloc, TransactionActionState>(
      listener: (context, state) {
        if (state is TransactionActionFailure) {
          AppHelpers.showSnackBar(
            context,
            'Gagal menghapus: ${state.error}',
            isError: true,
          );
        } else if (state is TransactionActionSuccess) {
          AppHelpers.showSnackBar(context, state.message);
          Navigator.pop(context);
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
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: AppColors.textPrimary,
                size: AppDimens.iconM,
              ),
              onPressed: () => Navigator.pop(context),
            ),
            title: Text('Detail Transaksi', style: AppStyles.heading3),
            centerTitle: true,
            actions: [
              IconButton(
                tooltip: 'Hapus transaksi',
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.negative,
                ),
                onPressed: () => _confirmDelete(context),
              ),
              const SizedBox(width: AppDimens.xs),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppDimens.screenHorizontal,
              AppDimens.md,
              AppDimens.screenHorizontal,
              AppDimens.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FintechHeroCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimens.s20,
                    vertical: AppDimens.lg,
                  ),
                  gradient: AppColors.isLight
                      ? LinearGradient(
                          colors: isIncome
                              ? const [Color(0xFFECFDF5), Color(0xFFFFFFFF)]
                              : const [Color(0xFFFEF2F2), Color(0xFFFFFFFF)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : LinearGradient(
                          colors: [
                            amountColor.withValues(alpha: 0.14),
                            AppColors.surfaceCard,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                  child: Column(
                    children: [
                      FintechIconBadge(
                        icon: isIncome
                            ? Icons.south_west_rounded
                            : Icons.north_east_rounded,
                        color: amountColor,
                        size: 56,
                        iconSize: 28,
                        isCircle: true,
                      ),
                      const SizedBox(height: AppDimens.md),
                      FintechStatusBadge(
                        label: isIncome ? 'Pemasukan' : 'Pengeluaran',
                        color: amountColor,
                      ),
                      const SizedBox(height: AppDimens.s12),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$amountPrefix$formattedAmount',
                          style: AppStyles.figureHero.copyWith(
                            color: amountColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppDimens.sm),
                      Text(
                        transaction.title.isNotEmpty
                            ? transaction.title
                            : (transaction.categoryName ?? 'Lainnya'),
                        style: AppStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimens.lg),
                const FintechSectionHeader(title: 'Informasi Transaksi'),
                const SizedBox(height: AppDimens.s12),
                Container(
                  padding: const EdgeInsets.all(AppDimens.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSection,
                    borderRadius: BorderRadius.circular(AppDimens.radiusXL),
                  ),
                  child: Column(
                    children: [
                      _buildDetailRow(
                        'Kategori',
                        transaction.categoryName?.isNotEmpty == true
                            ? transaction.categoryName!
                            : 'Lainnya',
                        Icons.category_outlined,
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppDimens.s12),
                        child: FintechHairlineDivider(indent: 48),
                      ),
                      _buildDetailRow(
                        'Jenis Transaksi',
                        isIncome ? 'Pemasukan' : 'Pengeluaran',
                        Icons.swap_horiz_rounded,
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppDimens.s12),
                        child: FintechHairlineDivider(indent: 48),
                      ),
                      _buildDetailRow(
                        'Tanggal & Waktu',
                        DateFormat(
                          'dd MMMM yyyy, HH:mm',
                          'id_ID',
                        ).format(transaction.date),
                        Icons.calendar_today_rounded,
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppDimens.s12),
                        child: FintechHairlineDivider(indent: 48),
                      ),
                      _buildDetailRow(
                        'Catatan',
                        transaction.notes?.isNotEmpty == true
                            ? transaction.notes!
                            : '-',
                        Icons.notes_rounded,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimens.screenHorizontal,
                AppDimens.sm,
                AppDimens.screenHorizontal,
                AppDimens.md,
              ),
              child: CustomButton(
                text: 'Edit Transaksi',
                usePill: true,
                height: AppDimens.buttonHeightL,
                gradient: AppColors.primaryButtonGradient,
                icon: Icon(
                  Icons.edit_outlined,
                  color: AppColors.onPrimary,
                  size: 18,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    AppMotion.route(
                      AddTransactionScreen(
                        isIncome: isIncome,
                        transactionForEdit: transaction,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String title, String value, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FintechIconBadge(
          icon: icon,
          color: AppColors.primary,
          size: 36,
          iconSize: 17,
          isCircle: true,
        ),
        const SizedBox(width: AppDimens.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppStyles.caption),
              const SizedBox(height: 3),
              Text(value, style: AppStyles.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}
