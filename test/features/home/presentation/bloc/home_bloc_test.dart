import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuan_track/features/home/domain/entities/transaction_entity.dart';
import 'package:cuan_track/features/home/domain/repositories/transaction_repository.dart';
import 'package:cuan_track/features/home/presentation/bloc/home_bloc.dart';
import 'package:cuan_track/features/home/presentation/bloc/home_event.dart';
import 'package:cuan_track/features/home/presentation/bloc/home_state.dart';

class _FakeTransactionRepository implements TransactionRepository {
  final List<TransactionEntity> transactions;
  int getAllCalls = 0;

  _FakeTransactionRepository(this.transactions);

  @override
  Future<List<TransactionEntity>> getAllTransactions(String userId) async {
    getAllCalls++;
    final copy = List<TransactionEntity>.from(transactions)
      ..sort((a, b) => b.date.compareTo(a.date));
    return copy;
  }

  @override
  Stream<void> watchTransactions(String userId) => const Stream.empty();

  @override
  Future<void> addTransaction(TransactionEntity transaction) =>
      throw UnimplementedError();

  @override
  Future<void> deleteTransaction(String id) => throw UnimplementedError();

  @override
  Future<Map<String, double>> getCurrentMonthExpenseChart(String userId) =>
      throw UnimplementedError();

  @override
  Future<double> getCurrentMonthExpenses(String userId) =>
      throw UnimplementedError();

  @override
  Future<double> getCurrentMonthIncome(String userId) =>
      throw UnimplementedError();

  @override
  Future<List<TransactionEntity>> getRecentTransactions(
    String userId, {
    int limit = 5,
  }) => throw UnimplementedError();

  @override
  Future<double> getTotalBalance(String userId) => throw UnimplementedError();

  @override
  Future<List<TransactionEntity>> getTransactionsForMonth(
    String userId,
    DateTime month,
  ) => throw UnimplementedError();

  @override
  Future<void> updateTransaction(TransactionEntity transaction) =>
      throw UnimplementedError();
}

TransactionEntity _trx({
  required String id,
  required double amount,
  required String type,
  required DateTime date,
  String? category,
}) {
  return TransactionEntity(
    id: id,
    userId: 'u1',
    title: 'Trx $id',
    amount: amount,
    type: type,
    categoryId: 'c1',
    categoryName: category ?? 'Makanan',
    paymentMethodId: 'p1',
    date: date,
  );
}

void main() {
  group('HomeBloc read-only aggregation & comparison', () {
    test(
      'computes totalBalance, current month stats, previous month % change, and sparkline in a single fetch',
      () async {
        final fakeRepo = _FakeTransactionRepository([
          // Prior month (November 2026): net +10,000,000
          _trx(
            id: '1',
            amount: 10000000,
            type: 'income',
            date: DateTime(2026, 11, 15),
            category: 'Gaji',
          ),
          // Current month (December 2026): +5,000,000 - 3,000,000 = +2,000,000
          _trx(
            id: '2',
            amount: 5000000,
            type: 'income',
            date: DateTime(2026, 12, 1),
            category: 'Gaji',
          ),
          _trx(
            id: '3',
            amount: 2000000,
            type: 'expense',
            date: DateTime(2026, 12, 5),
            category: 'Belanja',
          ),
          _trx(
            id: '4',
            amount: 1000000,
            type: 'expense',
            date: DateTime(2026, 12, 10),
            category: 'Makanan',
          ),
        ]);

        final bloc = HomeBloc(
          repository: fakeRepo,
          nowProvider: () => DateTime(2026, 12, 27),
        );

        final statesFuture = bloc.stream.where((s) => s is HomeLoaded).first;

        bloc.add(const LoadHomeData('u1'));
        final loaded = await statesFuture as HomeLoaded;

        expect(fakeRepo.getAllCalls, 1);
        expect(loaded.totalBalance, 12000000);
        expect(loaded.monthlyIncome, 5000000);
        expect(loaded.monthlyExpenses, 3000000);
        expect(loaded.monthlyNetCashflow, 2000000);
        expect(loaded.hasPreviousMonthData, isTrue);
        // (12M - 10M) / 10M * 100 = +20.0%
        expect(loaded.balanceChangePercent, closeTo(20.0, 0.001));
        expect(loaded.expenseChartData['Belanja'], 2000000);
        expect(loaded.expenseChartData['Makanan'], 1000000);
        expect(loaded.recentTransactions.length, 4);
        // Sparkline: start 10M -> +5M (15M) -> -2M (13M) -> -1M (12M)
        expect(loaded.balanceSparklinePoints, [
          10000000.0,
          15000000.0,
          13000000.0,
          12000000.0,
        ]);

        await bloc.close();
      },
    );

    test(
      'sets balanceChangePercent to null when there is no prior month data',
      () async {
        final fakeRepo = _FakeTransactionRepository([
          _trx(
            id: '1',
            amount: 1500000,
            type: 'income',
            date: DateTime(2026, 12, 5),
            category: 'Gaji',
          ),
        ]);

        final bloc = HomeBloc(
          repository: fakeRepo,
          nowProvider: () => DateTime(2026, 12, 27),
        );

        final statesFuture = bloc.stream.where((s) => s is HomeLoaded).first;

        bloc.add(const LoadHomeData('u1'));
        final loaded = await statesFuture as HomeLoaded;

        expect(loaded.hasPreviousMonthData, isFalse);
        expect(loaded.balanceChangePercent, isNull);
        expect(loaded.totalBalance, 1500000);
        expect(loaded.balanceSparklinePoints, [0.0, 1500000.0]);

        await bloc.close();
      },
    );
  });
}
