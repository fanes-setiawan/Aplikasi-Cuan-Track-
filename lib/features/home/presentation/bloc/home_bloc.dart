import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/transaction_entity.dart';
import '../../domain/repositories/transaction_repository.dart';
import 'home_event.dart';
import 'home_state.dart';

class HomeBloc extends Bloc<HomeEvent, HomeState> {
  final TransactionRepository repository;
  final DateTime Function() _nowProvider;
  StreamSubscription<void>? _transactionSubscription;

  HomeBloc({required this.repository, DateTime Function()? nowProvider})
    : _nowProvider = nowProvider ?? DateTime.now,
      super(HomeInitial()) {
    on<LoadHomeData>(_onLoadHomeData);
    on<StartListeningTransactions>(_onStartListening);
  }

  void _onStartListening(
    StartListeningTransactions event,
    Emitter<HomeState> emit,
  ) {
    _transactionSubscription?.cancel();
    _transactionSubscription = repository
        .watchTransactions(event.userId)
        .listen((_) {
          add(LoadHomeData(event.userId));
        });
  }

  Future<void> _onLoadHomeData(
    LoadHomeData event,
    Emitter<HomeState> emit,
  ) async {
    if (state is! HomeLoaded) {
      emit(HomeLoading());
    }
    try {
      // Single read-only fetch to avoid 5 duplicate full-collection reads.
      final allTransactions = await repository.getAllTransactions(event.userId);
      final now = _nowProvider();
      final startOfMonth = DateTime(now.year, now.month, 1);
      final startOfNextMonth = DateTime(now.year, now.month + 1, 1);

      double totalBalance = 0;
      double balanceBeforeCurrentMonth = 0;
      double monthlyIncome = 0;
      double monthlyExpenses = 0;
      bool hasPreviousMonthData = false;
      final Map<String, double> expenseChartData = {};
      final List<TransactionEntity> currentMonthTransactions = [];

      for (final trx in allTransactions) {
        final signedAmount = trx.type == 'income' ? trx.amount : -trx.amount;
        totalBalance += signedAmount;

        if (trx.date.isBefore(startOfMonth)) {
          hasPreviousMonthData = true;
          balanceBeforeCurrentMonth += signedAmount;
        } else if (trx.date.isBefore(startOfNextMonth)) {
          currentMonthTransactions.add(trx);
          if (trx.type == 'income') {
            monthlyIncome += trx.amount;
          } else {
            monthlyExpenses += trx.amount;
            final category = (trx.categoryName?.isNotEmpty == true)
                ? trx.categoryName!
                : 'Lainnya';
            expenseChartData[category] =
                (expenseChartData[category] ?? 0) + trx.amount;
          }
        }
      }

      // Compute accurate month-over-month balance change percentage only when
      // genuine prior-month data exists and denominator is non-zero.
      double? balanceChangePercent;
      if (hasPreviousMonthData && balanceBeforeCurrentMonth != 0) {
        balanceChangePercent =
            ((totalBalance - balanceBeforeCurrentMonth) /
                balanceBeforeCurrentMonth.abs()) *
            100;
      }

      // Build genuine cumulative balance sparkline for the current month.
      final List<double> sparklinePoints = [];
      if (currentMonthTransactions.isNotEmpty) {
        final chronological = List<TransactionEntity>.from(
          currentMonthTransactions,
        )..sort((a, b) => a.date.compareTo(b.date));

        double running = balanceBeforeCurrentMonth;
        sparklinePoints.add(running);
        for (final trx in chronological) {
          running += trx.type == 'income' ? trx.amount : -trx.amount;
          sparklinePoints.add(running);
        }
      }

      final recentTransactions = allTransactions.take(5).toList();

      emit(
        HomeLoaded(
          totalBalance: totalBalance,
          monthlyIncome: monthlyIncome,
          monthlyExpenses: monthlyExpenses,
          recentTransactions: recentTransactions,
          expenseChartData: expenseChartData,
          balanceChangePercent: balanceChangePercent,
          hasPreviousMonthData: hasPreviousMonthData,
          balanceSparklinePoints: sparklinePoints,
        ),
      );
    } catch (e) {
      emit(HomeError(e.toString()));
    }
  }

  @override
  Future<void> close() {
    _transactionSubscription?.cancel();
    return super.close();
  }
}
