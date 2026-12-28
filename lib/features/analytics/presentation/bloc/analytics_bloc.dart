import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../home/domain/entities/transaction_entity.dart';
import '../../../home/domain/repositories/transaction_repository.dart';
import 'analytics_event.dart';
import 'analytics_state.dart';

class AnalyticsBloc extends Bloc<AnalyticsEvent, AnalyticsState> {
  final TransactionRepository repository;
  StreamSubscription? _transactionSubscription;

  // Read-only in-memory cache to avoid redundant Firestore reads when
  // navigating between months; invalidated whenever watchTransactions fires.
  String? _cachedUserId;
  List<TransactionEntity>? _cachedTransactions;

  AnalyticsBloc({required this.repository}) : super(AnalyticsInitial()) {
    on<LoadAnalyticsEvent>(_onLoadAnalytics);
    on<AnalyticsTransactionsUpdated>(_onTransactionsUpdated);
  }

  Future<void> _onLoadAnalytics(
    LoadAnalyticsEvent event,
    Emitter<AnalyticsState> emit,
  ) async {
    final bool userChanged = _cachedUserId != event.userId;
    if (_cachedTransactions == null || userChanged) {
      emit(AnalyticsLoading());
    }

    try {
      if (userChanged || _transactionSubscription == null) {
        _cachedUserId = event.userId;
        _cachedTransactions = null;
        await _transactionSubscription?.cancel();
        _transactionSubscription = repository
            .watchTransactions(event.userId)
            .listen((_) {
              _cachedTransactions = null;
              add(AnalyticsTransactionsUpdated(event));
            });
      }

      await _fetchAndCalculate(
        event.userId,
        event.month,
        emit,
        forceRefresh: false,
      );
    } catch (e) {
      emit(AnalyticsError(e.toString()));
    }
  }

  Future<void> _onTransactionsUpdated(
    AnalyticsTransactionsUpdated event,
    Emitter<AnalyticsState> emit,
  ) async {
    try {
      final activeMonth = state is AnalyticsLoaded
          ? (state as AnalyticsLoaded).currentMonth
          : event.originalEvent.month;
      await _fetchAndCalculate(
        event.originalEvent.userId,
        activeMonth,
        emit,
        forceRefresh: true,
      );
    } catch (e) {
      emit(AnalyticsError(e.toString()));
    }
  }

  Future<void> _fetchAndCalculate(
    String userId,
    DateTime month,
    Emitter<AnalyticsState> emit, {
    required bool forceRefresh,
  }) async {
    if (forceRefresh ||
        _cachedTransactions == null ||
        _cachedUserId != userId) {
      _cachedTransactions = await repository.getAllTransactions(userId);
      _cachedUserId = userId;
    }

    final allTransactions = _cachedTransactions ?? const [];
    final normalizedMonth = DateTime(month.year, month.month, 1);
    final prevMonth = DateTime(month.year, month.month - 1, 1);

    // Prepare 6 consecutive calendar months ending at `normalizedMonth`.
    final List<DateTime> trendMonths = List.generate(
      6,
      (i) => DateTime(normalizedMonth.year, normalizedMonth.month - (5 - i), 1),
    );
    final Map<String, double> trendExpenseMap = {};
    final Map<String, double> trendIncomeMap = {};
    for (final m in trendMonths) {
      final key = '${m.year}-${m.month}';
      trendExpenseMap[key] = 0;
      trendIncomeMap[key] = 0;
    }

    double totalExpense = 0;
    double totalIncome = 0;
    double previousMonthExpense = 0;
    double previousMonthIncome = 0;
    final Map<String, double> expenseByCategory = {};
    final Map<String, double> incomeByCategory = {};

    for (final t in allTransactions) {
      final tYear = t.date.year;
      final tMonth = t.date.month;
      final monthKey = '$tYear-$tMonth';

      if (trendExpenseMap.containsKey(monthKey)) {
        if (t.type == 'expense') {
          trendExpenseMap[monthKey] = trendExpenseMap[monthKey]! + t.amount;
        } else if (t.type == 'income') {
          trendIncomeMap[monthKey] = trendIncomeMap[monthKey]! + t.amount;
        }
      }

      if (tYear == prevMonth.year && tMonth == prevMonth.month) {
        if (t.type == 'expense') {
          previousMonthExpense += t.amount;
        } else if (t.type == 'income') {
          previousMonthIncome += t.amount;
        }
      }

      if (tYear == normalizedMonth.year && tMonth == normalizedMonth.month) {
        final category = t.categoryName?.isNotEmpty == true
            ? t.categoryName!
            : 'Lainnya';
        if (t.type == 'expense') {
          totalExpense += t.amount;
          expenseByCategory[category] =
              (expenseByCategory[category] ?? 0) + t.amount;
        } else if (t.type == 'income') {
          totalIncome += t.amount;
          incomeByCategory[category] =
              (incomeByCategory[category] ?? 0) + t.amount;
        }
      }
    }

    final expensesList = _buildCategoryList(
      expenseByCategory,
      totalExpense,
      AppColors.categoryPalette,
    );
    final incomesList = _buildCategoryList(incomeByCategory, totalIncome, [
      AppColors.primary,
      AppColors.emeraldBright,
      AppColors.info,
      const Color(0xFF06B6D4),
      AppColors.purple,
      AppColors.warning,
    ]);

    final sixMonthTrends = trendMonths
        .map(
          (m) => MonthlyTrendPoint(
            month: m,
            expense: trendExpenseMap['${m.year}-${m.month}'] ?? 0,
            income: trendIncomeMap['${m.year}-${m.month}'] ?? 0,
          ),
        )
        .toList();

    emit(
      AnalyticsLoaded(
        expenses: expensesList,
        totalExpense: totalExpense,
        incomes: incomesList,
        totalIncome: totalIncome,
        sixMonthTrends: sixMonthTrends,
        previousMonthExpense: previousMonthExpense,
        previousMonthIncome: previousMonthIncome,
        currentMonth: normalizedMonth,
      ),
    );
  }

  List<CategoryExpenseData> _buildCategoryList(
    Map<String, double> map,
    double total,
    List<Color> palette,
  ) {
    final sorted = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final List<CategoryExpenseData> result = [];
    int colorIndex = 0;
    for (final entry in sorted) {
      if (entry.value > 0) {
        result.add(
          CategoryExpenseData(
            categoryName: entry.key,
            amount: entry.value,
            percentage: total > 0 ? (entry.value / total) * 100 : 0,
            color: palette[colorIndex % palette.length],
          ),
        );
        colorIndex++;
      }
    }
    return result;
  }

  @override
  Future<void> close() {
    _transactionSubscription?.cancel();
    return super.close();
  }
}
