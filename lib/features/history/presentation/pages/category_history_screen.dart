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
import '../../../home/domain/entities/transaction_entity.dart';
import '../../../transaction/presentation/pages/transaction_detail_screen.dart';
import '../bloc/history_bloc.dart';
import '../bloc/history_event.dart';
import '../bloc/history_state.dart';

class CategoryHistoryScreen extends StatelessWidget {
  final String categoryName;
  final DateTime month;
  final Color categoryColor;

  const CategoryHistoryScreen({
    super.key,
    required this.categoryName,
    required this.month,
    required this.categoryColor,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider<HistoryBloc>(
      create: (_) => di.sl<HistoryBloc>(),
      child: _CategoryHistoryView(
        categoryName: categoryName,
        month: month,
        categoryColor: categoryColor,
      ),
    );
  }
}

class _CategoryHistoryView extends StatefulWidget {
  final String categoryName;
  final DateTime month;
  final Color categoryColor;

  const _CategoryHistoryView({
    required this.categoryName,
    required this.month,
    required this.categoryColor,
  });

  @override
  State<_CategoryHistoryView> createState() => _CategoryHistoryViewState();
}

class _CategoryHistoryViewState extends State<_CategoryHistoryView> {
  String _userId = '';

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _userId = user.uid;
      context.read<HistoryBloc>().add(ChangeMonthEvent(_userId, widget.month));
    }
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
    final monthStr = DateFormat('MMMM yyyy', 'id_ID').format(widget.month);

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
          title: Column(
            children: [
              Text(widget.categoryName, style: AppStyles.heading3),
              Text(
                monthStr,
                style: AppStyles.caption.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        body: BlocBuilder<HistoryBloc, HistoryState>(
          builder: (context, state) {
            if (state is HistoryInitial || state is HistoryLoading) {
              return _buildShimmer();
            }

            if (state is HistoryError) {
              return Center(
                child: EmptyState(
                  title: 'Gagal memuat data',
                  subtitle: state.message,
                  actionLabel: 'Coba lagi',
                  onAction: () {
                    if (_userId.isNotEmpty) {
                      context.read<HistoryBloc>().add(
                        ChangeMonthEvent(_userId, widget.month),
                      );
                    }
                  },
                ),
              );
            }

            if (state is HistoryLoaded) {
              final filtered =
                  state.transactions
                      .where((t) => t.categoryName == widget.categoryName)
                      .toList()
                    ..sort((a, b) => b.date.compareTo(a.date));

              if (filtered.isEmpty) {
                return const EmptyState(
                  title: 'Tidak Ada Transaksi',
                  subtitle:
                      'Tidak ada transaksi untuk kategori ini di bulan ini.',
                );
              }

              double totalAmount = 0;
              for (final t in filtered) {
                totalAmount += t.amount;
              }
              final average = totalAmount / filtered.length;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppDimens.screenHorizontal,
                  AppDimens.sm,
                  AppDimens.screenHorizontal,
                  AppDimens.xl * 2,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSummaryCard(filtered.length, totalAmount, average),
                    const SizedBox(height: AppDimens.lg),
                    FintechSectionHeader(
                      title: 'Daftar Transaksi',
                      trailing: FintechStatusBadge(
                        label: '${filtered.length} item',
                        color: widget.categoryColor,
                      ),
                    ),
                    const SizedBox(height: AppDimens.s12),
                    _buildTransactionCardList(filtered, totalAmount),
                  ],
                ),
              );
            }
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  Widget _buildSummaryCard(int count, double total, double average) {
    return FintechCard(
      padding: const EdgeInsets.all(AppDimens.s20),
      gradient: LinearGradient(
        colors: [
          widget.categoryColor.withValues(alpha: 0.28),
          AppColors.surfaceCard,
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderColor: widget.categoryColor.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FintechIconBadge(
                icon: Icons.category_rounded,
                color: widget.categoryColor,
                size: 38,
                iconSize: 18,
              ),
              const SizedBox(width: AppDimens.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TOTAL ${widget.categoryName.toUpperCase()}',
                      style: AppStyles.caption.copyWith(
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _formatCurrency(total),
                        style: AppStyles.figureLarge,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimens.md),
          Divider(height: 1, color: AppColors.hairline),
          const SizedBox(height: AppDimens.s12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Jumlah transaksi', style: AppStyles.caption),
                    const SizedBox(height: 2),
                    Text('$count transaksi', style: AppStyles.figureCompact),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Rata-rata / transaksi', style: AppStyles.caption),
                    const SizedBox(height: 2),
                    Text(
                      _formatCurrency(average),
                      style: AppStyles.figureCompact,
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

  Widget _buildTransactionCardList(
    List<TransactionEntity> transactions,
    double totalAmount,
  ) {
    return FintechCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          ...transactions.asMap().entries.map((entry) {
            final index = entry.key;
            final t = entry.value;
            final isExpense = t.type == 'expense';
            final amountColor = isExpense
                ? AppColors.negative
                : AppColors.positive;
            final amountSign = isExpense ? '-' : '+';
            final displayTitle = (t.notes?.isNotEmpty == true)
                ? t.notes!
                : (t.title.isNotEmpty ? t.title : (t.categoryName ?? '-'));
            final dateStr = DateFormat(
              'dd MMM yyyy · HH:mm',
              'id_ID',
            ).format(t.date);

            return Column(
              children: [
                InkWell(
                  onTap: () => Navigator.push(
                    context,
                    AppMotion.route(TransactionDetailScreen(transaction: t)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimens.md,
                      vertical: AppDimens.s12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: widget.categoryColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${index + 1}',
                            style: AppStyles.percentMono.copyWith(
                              color: widget.categoryColor,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppDimens.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayTitle,
                                style: AppStyles.bodyMedium,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(dateStr, style: AppStyles.caption),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppDimens.sm),
                        Text(
                          '$amountSign${_formatCurrency(t.amount)}',
                          style: AppStyles.figureCompact.copyWith(
                            color: amountColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(
                  height: 1,
                  color: AppColors.hairline,
                  indent: AppDimens.md,
                  endIndent: AppDimens.md,
                ),
              ],
            );
          }),
          Padding(
            padding: const EdgeInsets.all(AppDimens.md),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'TOTAL (${transactions.length} transaksi)',
                  style: AppStyles.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  _formatCurrency(totalAmount),
                  style: AppStyles.figureMedium.copyWith(
                    color: widget.categoryColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShimmer() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimens.screenHorizontal),
      child: AppShimmer(
        child: Column(
          children: [
            AppShimmer.rectangular(
              height: 124,
              borderRadius: AppDimens.radiusCard,
            ),
            const SizedBox(height: AppDimens.lg),
            AppShimmer.rectangular(
              height: 280,
              borderRadius: AppDimens.radiusCard,
            ),
          ],
        ),
      ),
    );
  }
}
