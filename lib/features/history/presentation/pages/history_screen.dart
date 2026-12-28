// ignore_for_file: use_build_context_synchronously

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/pdf_report_generator.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/app_shimmer.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../home/domain/entities/transaction_entity.dart';
import '../../../transaction/presentation/pages/add_transaction_screen.dart';
import '../../../transaction/presentation/pages/transaction_detail_screen.dart';
import '../bloc/history_bloc.dart';
import '../bloc/history_event.dart';
import '../bloc/history_state.dart';
import 'all_time_report_screen.dart';

class HistoryScreen extends StatefulWidget {
  final bool showBackButton;
  final String? userIdOverride;
  const HistoryScreen({
    super.key,
    this.showBackButton = false,
    this.userIdOverride,
  });

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  String _userId = '';
  String _selectedTypeFilter = 'Semua'; // 'Semua', 'income', 'expense'
  String _selectedCategoryFilter = 'Semua';
  String _searchQuery = '';
  bool _pendingMonthRecovery = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentMonth();
  }

  void _loadCurrentMonth() {
    if (_userId.isEmpty) {
      if (widget.userIdOverride != null && widget.userIdOverride!.isNotEmpty) {
        _userId = widget.userIdOverride!;
      } else {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          _userId = user.uid;
        }
      }
    }
    if (_userId.isNotEmpty) {
      context.read<HistoryBloc>().add(ChangeMonthEvent(_userId, _selectedDate));
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _changeMonth(int offset) {
    setState(() {
      _selectedDate = DateTime(
        _selectedDate.year,
        _selectedDate.month + offset,
        1,
      );
      _selectedCategoryFilter = 'Semua';
    });
    if (_userId.isNotEmpty) {
      context.read<HistoryBloc>().add(ChangeMonthEvent(_userId, _selectedDate));
    }
  }

  Future<void> _pickMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Pilih Tanggal / Bulan',
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = DateTime(picked.year, picked.month, 1);
        _selectedCategoryFilter = 'Semua';
      });
      if (_userId.isNotEmpty) {
        context.read<HistoryBloc>().add(
          ChangeMonthEvent(_userId, _selectedDate),
        );
      }
    }
  }

  Future<void> _onRefresh() async {
    if (_userId.isEmpty) return;
    context.read<HistoryBloc>().add(ChangeMonthEvent(_userId, _selectedDate));
  }

  String _formatCurrency(double amount) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(amount);
  }

  String _monthTitle(DateTime date) {
    final formatted = DateFormat('MMMM yyyy', 'id_ID').format(date);
    if (formatted.isEmpty) return formatted;
    return formatted[0].toUpperCase() + formatted.substring(1);
  }

  String _dateGroupLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Hari ini';
    if (diff == 1) return 'Kemarin';
    return DateFormat('dd MMM yyyy', 'id_ID').format(date);
  }

  IconData _categoryIcon(String? categoryName, bool isExpense) {
    final name = (categoryName ?? '').toLowerCase();
    if (name.contains('gaji') || name.contains('salary')) {
      return Icons.payments_rounded;
    }
    if (name.contains('bonus')) return Icons.stars_rounded;
    if (name.contains('invest')) return Icons.trending_up_rounded;
    if (name.contains('makan') ||
        name.contains('minum') ||
        name.contains('kopi')) {
      return Icons.restaurant_rounded;
    }
    if (name.contains('transport') || name.contains('bensin')) {
      return Icons.directions_car_rounded;
    }
    if (name.contains('belanja')) return Icons.shopping_cart_rounded;
    if (name.contains('internet') ||
        name.contains('wifi') ||
        name.contains('tagihan')) {
      return Icons.wifi_rounded;
    }
    if (name.contains('hiburan')) return Icons.theater_comedy_rounded;
    return isExpense ? Icons.north_east_rounded : Icons.south_west_rounded;
  }

  Color _categoryColor(String? categoryName, bool isExpense) {
    if (!isExpense) return AppColors.positive;
    final name = (categoryName ?? '').toLowerCase();
    if (name.contains('belanja')) return AppColors.info;
    if (name.contains('makan') || name.contains('minum')) {
      return AppColors.negative;
    }
    if (name.contains('transport')) return AppColors.warning;
    if (name.contains('hiburan')) return AppColors.purple;
    if (name.contains('internet') || name.contains('tagihan')) {
      return const Color(0xFF06B6D4);
    }
    return AppColors.primary;
  }

  List<TransactionEntity> _applyFilters(List<TransactionEntity> transactions) {
    final query = _searchQuery.trim().toLowerCase();
    return transactions.where((t) {
      if (_selectedTypeFilter != 'Semua' && t.type != _selectedTypeFilter) {
        return false;
      }
      if (_selectedCategoryFilter != 'Semua' &&
          t.categoryName != _selectedCategoryFilter) {
        return false;
      }
      if (query.isNotEmpty) {
        final inTitle = t.title.toLowerCase().contains(query);
        final inCategory = (t.categoryName ?? '').toLowerCase().contains(query);
        final inNotes = (t.notes ?? '').toLowerCase().contains(query);
        if (!inTitle && !inCategory && !inNotes) return false;
      }
      return true;
    }).toList();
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
          leading: widget.showBackButton
              ? IconButton(
                  icon: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: AppColors.textPrimary,
                    size: AppDimens.iconM,
                  ),
                  onPressed: () => Navigator.pop(context),
                )
              : null,
          title: Text('Riwayat Transaksi', style: AppStyles.heading2),
          actions: [
            IconButton(
              tooltip: 'Laporan Sepanjang Masa',
              onPressed: () {
                Navigator.push(
                  context,
                  AppMotion.route(const AllTimeReportScreen()),
                ).then((_) {
                  final user = FirebaseAuth.instance.currentUser;
                  if (user != null && mounted) {
                    context.read<HistoryBloc>().add(
                      ChangeMonthEvent(user.uid, _selectedDate),
                    );
                  }
                });
              },
              icon: Icon(
                Icons.description_outlined,
                color: AppColors.textSecondary,
                size: 21,
              ),
            ),
            IconButton(
              tooltip: 'Unduh PDF Bulanan',
              onPressed: () => _showReportPreview(context),
              icon: Icon(
                Icons.picture_as_pdf_outlined,
                color: AppColors.textSecondary,
                size: 21,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: AppDimens.s12),
              child: Center(
                child: AppInteractiveScale(
                  enableHaptics: true,
                  onTap: () {
                    Navigator.push(
                      context,
                      AppMotion.route(const AddTransactionScreen()),
                    );
                  },
                  child: Tooltip(
                    message: 'Tambah Transaksi',
                    child: Container(
                      width: 36,
                      height: 36,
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
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: BlocBuilder<HistoryBloc, HistoryState>(
          builder: (context, state) {
            if (state is HistoryInitial || state is HistoryLoading) {
              return _buildHistoryShimmer();
            }

            if (state is HistoryError) {
              return Center(
                child: EmptyState(
                  title: 'Gagal memuat riwayat',
                  subtitle: state.message,
                  actionLabel: 'Coba lagi',
                  onAction: _onRefresh,
                ),
              );
            }

            if (state is HistoryLoaded) {
              _pendingMonthRecovery = false;
              final filtered = _applyFilters(state.transactions);
              final hasActiveFilter =
                  _searchQuery.trim().isNotEmpty ||
                  _selectedTypeFilter != 'Semua' ||
                  _selectedCategoryFilter != 'Semua';

              return RefreshIndicator(
                color: AppColors.primary,
                backgroundColor: AppColors.surfaceCard,
                onRefresh: _onRefresh,
                child: AnimationLimiter(
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: AppDimens.xl * 2),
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
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppDimens.screenHorizontal,
                              AppDimens.sm,
                              AppDimens.screenHorizontal,
                              AppDimens.s12,
                            ),
                            child: FintechSearchBar(
                              controller: _searchController,
                              hintText: 'Cari transaksi, kategori, catatan...',
                              onChanged: (val) =>
                                  setState(() => _searchQuery = val),
                            ),
                          ),
                          _buildTypeAndCalendarRow(),
                          const SizedBox(height: AppDimens.s12),
                          _buildMonthNavigator(),
                          if (state.transactions.isNotEmpty) ...[
                            const SizedBox(height: AppDimens.s12),
                            _buildCategoryFilters(state.transactions),
                          ],
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppDimens.screenHorizontal,
                              AppDimens.md,
                              AppDimens.screenHorizontal,
                              AppDimens.sm,
                            ),
                            child: _buildMonthlySummaryCard(state),
                          ),
                          _buildTransactionList(
                            filtered,
                            hasTransactionsInMonth:
                                state.transactions.isNotEmpty,
                            hasActiveFilter: hasActiveFilter,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }
            // Defensive recovery: if shared HistoryBloc ever holds a non-monthly
            // state (e.g. AllTimeHistoryLoaded), reload the selected month
            // instead of rendering an empty screen.
            if (!_pendingMonthRecovery) {
              _pendingMonthRecovery = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                _pendingMonthRecovery = false;
                _loadCurrentMonth();
              });
            }
            return _buildHistoryShimmer();
          },
        ),
      ),
    );
  }

  Widget _buildTypeAndCalendarRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.screenHorizontal,
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FintechFilterChip(
                    label: 'Semua',
                    selected: _selectedTypeFilter == 'Semua',
                    onTap: () => setState(() => _selectedTypeFilter = 'Semua'),
                  ),
                  const SizedBox(width: AppDimens.sm),
                  FintechFilterChip(
                    label: 'Pemasukan',
                    selected: _selectedTypeFilter == 'income',
                    onTap: () => setState(() => _selectedTypeFilter = 'income'),
                  ),
                  const SizedBox(width: AppDimens.sm),
                  FintechFilterChip(
                    label: 'Pengeluaran',
                    selected: _selectedTypeFilter == 'expense',
                    onTap: () =>
                        setState(() => _selectedTypeFilter = 'expense'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppDimens.sm),
          Material(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(AppDimens.radiusM),
            child: InkWell(
              onTap: _pickMonth,
              borderRadius: BorderRadius.circular(AppDimens.radiusM),
              child: Container(
                width: 38,
                height: 36,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppDimens.radiusM),
                  border: Border.all(color: AppColors.hairline),
                ),
                child: Icon(
                  Icons.calendar_today_rounded,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthNavigator() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.screenHorizontal,
      ),
      child: Container(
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
            GestureDetector(
              onTap: _pickMonth,
              child: Text(
                _monthTitle(_selectedDate),
                style: AppStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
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
      ),
    );
  }

  Widget _buildCategoryFilters(List<TransactionEntity> transactions) {
    final categories = <String>{};
    for (final t in transactions) {
      if (t.categoryName?.isNotEmpty == true) {
        categories.add(t.categoryName!);
      }
    }
    if (categories.isEmpty) return const SizedBox.shrink();

    final categoryList = ['Semua', ...categories.toList()..sort()];
    final isLight = AppColors.isLight;
    final activeFg = isLight ? AppColors.primary : AppColors.emeraldBright;
    return SizedBox(
      height: 36,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimens.screenHorizontal,
        ),
        scrollDirection: Axis.horizontal,
        itemCount: categoryList.length,
        separatorBuilder: (context, index) =>
            const SizedBox(width: AppDimens.sm),
        itemBuilder: (context, index) {
          final category = categoryList[index];
          final isSelected = category == _selectedCategoryFilter;
          return GestureDetector(
            onTap: () => setState(() => _selectedCategoryFilter = category),
            child: AnimatedContainer(
              duration: AppMotion.fast,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: isSelected
                    ? (isLight ? AppColors.emeraldMuted : AppColors.emeraldTint)
                    : AppColors.surfaceSection,
                borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                border: Border.all(
                  color: isSelected ? AppColors.primary : Colors.transparent,
                  width: 1.2,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                category,
                style: AppStyles.caption.copyWith(
                  color: isSelected ? activeFg : AppColors.textSecondary,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMonthlySummaryCard(HistoryLoaded state) {
    final net = state.totalIncome - state.totalExpense;
    return FintechSummaryStrip(
      items: [
        FintechSummaryItem(
          label: 'Pemasukan',
          value: _formatCurrency(state.totalIncome),
          icon: Icons.arrow_upward_rounded,
          accentColor: AppColors.positive,
          valueColor: AppColors.positive,
        ),
        FintechSummaryItem(
          label: 'Pengeluaran',
          value: _formatCurrency(state.totalExpense),
          icon: Icons.arrow_downward_rounded,
          accentColor: AppColors.negative,
          valueColor: AppColors.negative,
        ),
        FintechSummaryItem(
          label: 'Selisih',
          value: _formatCurrency(net),
          icon: Icons.account_balance_wallet_outlined,
          accentColor: net >= 0
              ? (AppColors.isLight ? AppColors.purple : AppColors.info)
              : AppColors.negative,
          valueColor: net >= 0 ? AppColors.textPrimary : AppColors.negative,
        ),
      ],
    );
  }

  Widget _buildTransactionList(
    List<TransactionEntity> displayedTransactions, {
    required bool hasTransactionsInMonth,
    required bool hasActiveFilter,
  }) {
    if (displayedTransactions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimens.screenHorizontal,
          vertical: AppDimens.md,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceSection,
            borderRadius: BorderRadius.circular(AppDimens.radiusXL),
          ),
          child: EmptyState(
            title: hasActiveFilter && hasTransactionsInMonth
                ? 'Tidak ada hasil cocok'
                : 'Belum ada transaksi',
            subtitle: hasActiveFilter && hasTransactionsInMonth
                ? 'Coba ubah kata kunci pencarian atau reset filter aktif.'
                : 'Tidak ada catatan transaksi untuk bulan ${_monthTitle(_selectedDate)}.',
            actionLabel: hasActiveFilter && hasTransactionsInMonth
                ? 'Reset Filter'
                : 'Tambah Transaksi',
            onAction: () {
              if (hasActiveFilter && hasTransactionsInMonth) {
                setState(() {
                  _searchController.clear();
                  _searchQuery = '';
                  _selectedTypeFilter = 'Semua';
                  _selectedCategoryFilter = 'Semua';
                });
              } else {
                Navigator.push(
                  context,
                  AppMotion.route(const AddTransactionScreen()),
                );
              }
            },
          ),
        ),
      );
    }

    final Map<String, List<TransactionEntity>> grouped = {};
    for (final t in displayedTransactions) {
      final dateStr = _dateGroupLabel(t.date);
      grouped.putIfAbsent(dateStr, () => []).add(t);
    }

    final List<Widget> listWidgets = [];
    grouped.forEach((dateStr, trxs) {
      listWidgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimens.screenHorizontal,
            AppDimens.md,
            AppDimens.screenHorizontal,
            AppDimens.sm,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                dateStr,
                style: AppStyles.caption.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${trxs.length} transaksi',
                style: AppStyles.caption.copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      );
      listWidgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.screenHorizontal,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceSection,
              borderRadius: BorderRadius.circular(AppDimens.radiusXL),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppDimens.radiusXL),
              child: Column(
                children: trxs.asMap().entries.map((entry) {
                  final isLast = entry.key == trxs.length - 1;
                  return Column(
                    children: [
                      _buildHistoryItem(entry.value, entry.key == 0, isLast),
                      if (!isLast) const FintechHairlineDivider(indent: 68),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      );
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: listWidgets,
    );
  }

  Widget _buildHistoryItem(TransactionEntity t, bool isFirst, bool isLast) {
    final isExpense = t.type == 'expense';
    final amountColor = isExpense ? AppColors.negative : AppColors.positive;
    final amountSign = isExpense ? '-' : '+';
    final timeStr = DateFormat('HH:mm', 'id_ID').format(t.date);
    final badgeColor = _categoryColor(t.categoryName, isExpense);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            AppMotion.route(TransactionDetailScreen(transaction: t)),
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
                icon: _categoryIcon(t.categoryName, isExpense),
                color: badgeColor,
                size: 40,
                iconSize: 19,
                isCircle: true,
              ),
              const SizedBox(width: AppDimens.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.title.isNotEmpty
                          ? t.title
                          : ((t.notes?.isNotEmpty == true)
                                ? t.notes!
                                : (t.categoryName ?? 'Transaksi')),
                      style: AppStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$timeStr · ${t.categoryName ?? 'Lainnya'}',
                      style: AppStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppDimens.sm),
              Text(
                '$amountSign${_formatCurrency(t.amount)}',
                style: AppStyles.figureCompact.copyWith(
                  fontWeight: FontWeight.w700,
                  color: amountColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showReportPreview(BuildContext context) {
    final state = context.read<HistoryBloc>().state;
    if (state is! HistoryLoaded) return;

    final balance = state.totalIncome - state.totalExpense;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppDimens.radiusXL),
            ),
            border: Border(top: BorderSide(color: AppColors.hairline)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppDimens.lg),
          child: SafeArea(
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
                const SizedBox(height: AppDimens.lg),
                Text('Pratinjau Laporan Bulanan', style: AppStyles.heading2),
                const SizedBox(height: AppDimens.lg),
                FintechCard(
                  color: AppColors.surfaceElevated,
                  padding: const EdgeInsets.all(AppDimens.s20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Laporan Keuangan', style: AppStyles.bodyMedium),
                      const SizedBox(height: 2),
                      Text(
                        _monthTitle(state.currentMonth),
                        style: AppStyles.caption,
                      ),
                      const SizedBox(height: AppDimens.lg),
                      Text('Arus kas bersih', style: AppStyles.caption),
                      const SizedBox(height: AppDimens.xs),
                      Text(
                        _formatCurrency(balance),
                        style: AppStyles.figureLarge,
                      ),
                      const SizedBox(height: AppDimens.lg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Pemasukan',
                            style: AppStyles.caption.copyWith(
                              color: AppColors.positive,
                            ),
                          ),
                          Text(
                            'Pengeluaran',
                            style: AppStyles.caption.copyWith(
                              color: AppColors.negative,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimens.sm),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(
                          AppDimens.radiusPill,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: state.totalIncome > 0
                                  ? state.totalIncome.toInt()
                                  : 1,
                              child: Container(
                                height: 7,
                                color: AppColors.positive,
                              ),
                            ),
                            Expanded(
                              flex: state.totalExpense > 0
                                  ? state.totalExpense.toInt()
                                  : 1,
                              child: Container(
                                height: 7,
                                color: AppColors.negative,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppDimens.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _formatCurrency(state.totalIncome),
                            style: AppStyles.metaMono.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            _formatCurrency(state.totalExpense),
                            style: AppStyles.metaMono.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimens.lg),
                CustomButton(
                  text: 'Unduh PDF',
                  usePill: true,
                  gradient: AppColors.primaryButtonGradient,
                  icon: Icon(
                    Icons.picture_as_pdf_outlined,
                    color: AppColors.onPrimary,
                    size: 20,
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    PdfReportGenerator.generateAndDownloadReport(state);
                  },
                ),
                const SizedBox(height: AppDimens.lg),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHistoryShimmer() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.screenHorizontal,
        vertical: AppDimens.sm,
      ),
      child: AppShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppShimmer.rectangular(height: 46, borderRadius: AppDimens.radiusL),
            const SizedBox(height: AppDimens.s12),
            Row(
              children: List.generate(
                3,
                (_) => Padding(
                  padding: const EdgeInsets.only(right: AppDimens.sm),
                  child: AppShimmer.rectangular(
                    width: 82,
                    height: 34,
                    borderRadius: AppDimens.radiusPill,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppDimens.s12),
            AppShimmer.rectangular(height: 48, borderRadius: AppDimens.radiusM),
            const SizedBox(height: AppDimens.md),
            AppShimmer.rectangular(
              height: 78,
              borderRadius: AppDimens.radiusCard,
            ),
            const SizedBox(height: AppDimens.lg),
            ...List.generate(
              5,
              (_) => Padding(
                padding: const EdgeInsets.only(bottom: AppDimens.sm),
                child: AppShimmer.rectangular(
                  height: 66,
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
