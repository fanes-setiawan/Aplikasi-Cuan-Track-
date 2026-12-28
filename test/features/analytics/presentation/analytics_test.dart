import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:cuan_track/features/analytics/presentation/bloc/analytics_bloc.dart';
import 'package:cuan_track/features/analytics/presentation/bloc/analytics_event.dart';
import 'package:cuan_track/features/analytics/presentation/bloc/analytics_state.dart';
import 'package:cuan_track/features/analytics/presentation/pages/analytics_screen.dart';
import 'package:cuan_track/features/home/domain/entities/transaction_entity.dart';
import 'package:cuan_track/features/home/domain/repositories/transaction_repository.dart';
import 'package:cuan_track/features/home/presentation/bloc/analysis/analysis_bloc.dart';
import 'package:cuan_track/features/home/presentation/bloc/analysis/analysis_event.dart';
import 'package:cuan_track/features/home/presentation/pages/comparative_analysis_screen.dart';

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
  Future<List<TransactionEntity>> getTransactionsForMonth(
    String userId,
    DateTime month,
  ) async {
    return transactions
        .where((t) => t.date.year == month.year && t.date.month == month.month)
        .toList();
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
  Future<void> updateTransaction(TransactionEntity transaction) =>
      throw UnimplementedError();
}

TransactionEntity _trx({
  required String id,
  required double amount,
  required String type,
  required DateTime date,
  required String category,
}) {
  return TransactionEntity(
    id: id,
    userId: 'u1',
    title: 'Trx $id',
    amount: amount,
    type: type,
    categoryId: 'c_$category',
    categoryName: category,
    paymentMethodId: 'p1',
    date: date,
  );
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('id_ID', null);
  });

  group('AnalyticsBloc read-only calculations', () {
    test(
      'computes income, expense, exact category percentages, 6-month trend, and caches reads across month switches',
      () async {
        final fakeRepo = _FakeTransactionRepository([
          // Aug 2026 (within 6 months of Jan 2027)
          _trx(
            id: '1',
            amount: 1000000,
            type: 'expense',
            date: DateTime(2026, 8, 10),
            category: 'Belanja',
          ),
          // Dec 2026 (previous month of Jan 2027)
          _trx(
            id: '2',
            amount: 2000000,
            type: 'expense',
            date: DateTime(2026, 12, 15),
            category: 'Makanan',
          ),
          _trx(
            id: '3',
            amount: 5000000,
            type: 'income',
            date: DateTime(2026, 12, 1),
            category: 'Gaji',
          ),
          // Jan 2027 (target month)
          _trx(
            id: '4',
            amount: 3000000,
            type: 'expense',
            date: DateTime(2027, 1, 5),
            category: 'Makanan',
          ),
          _trx(
            id: '5',
            amount: 1000000,
            type: 'expense',
            date: DateTime(2027, 1, 12),
            category: 'Transportasi',
          ),
          _trx(
            id: '6',
            amount: 8000000,
            type: 'income',
            date: DateTime(2027, 1, 2),
            category: 'Gaji',
          ),
          _trx(
            id: '7',
            amount: 2000000,
            type: 'income',
            date: DateTime(2027, 1, 20),
            category: 'Bonus',
          ),
        ]);

        final bloc = AnalyticsBloc(repository: fakeRepo);
        final firstLoaded = bloc.stream
            .where((s) => s is AnalyticsLoaded)
            .first;

        bloc.add(LoadAnalyticsEvent('u1', DateTime(2027, 1, 1)));
        final state = await firstLoaded as AnalyticsLoaded;

        expect(fakeRepo.getAllCalls, 1);
        expect(state.totalExpense, 4000000);
        expect(state.totalIncome, 10000000);
        expect(state.netCashflow, 6000000);

        // Exact category percentage accuracy
        expect(state.expenses.length, 2);
        expect(state.expenses[0].categoryName, 'Makanan');
        expect(state.expenses[0].percentage, closeTo(75.0, 0.001));
        expect(state.expenses[1].categoryName, 'Transportasi');
        expect(state.expenses[1].percentage, closeTo(25.0, 0.001));

        expect(state.incomes.length, 2);
        expect(state.incomes[0].categoryName, 'Gaji');
        expect(state.incomes[0].percentage, closeTo(80.0, 0.001));
        expect(state.incomes[1].categoryName, 'Bonus');
        expect(state.incomes[1].percentage, closeTo(20.0, 0.001));

        // 6-month trend: Aug 2026 .. Jan 2027
        expect(state.sixMonthTrends.length, 6);
        expect(state.sixMonthTrends.first.month, DateTime(2026, 8, 1));
        expect(state.sixMonthTrends.first.expense, 1000000);
        expect(state.sixMonthTrends[4].month, DateTime(2026, 12, 1));
        expect(state.sixMonthTrends[4].expense, 2000000);
        expect(state.sixMonthTrends[4].income, 5000000);
        expect(state.sixMonthTrends.last.month, DateTime(2027, 1, 1));
        expect(state.sixMonthTrends.last.expense, 4000000);
        expect(state.sixMonthTrends.last.income, 10000000);

        // Month-over-month % accuracy
        expect(state.expenseChangePercent, closeTo(100.0, 0.001));
        expect(state.incomeChangePercent, closeTo(100.0, 0.001));

        // Switching months reuses in-memory cache (still 1 Firestore read!)
        final secondLoaded = bloc.stream
            .where((s) => s is AnalyticsLoaded)
            .first;
        bloc.add(LoadAnalyticsEvent('u1', DateTime(2026, 12, 1)));
        final decState = await secondLoaded as AnalyticsLoaded;
        expect(fakeRepo.getAllCalls, 1);
        expect(decState.totalExpense, 2000000);
        expect(decState.totalIncome, 5000000);

        await bloc.close();
      },
    );

    test(
      'handles empty period and zero-denominator comparisons safely',
      () async {
        final fakeRepo = _FakeTransactionRepository([
          _trx(
            id: '1',
            amount: 500000,
            type: 'expense',
            date: DateTime(2026, 12, 5),
            category: 'Makanan',
          ),
        ]);

        final bloc = AnalyticsBloc(repository: fakeRepo);

        // Month with data but zero previous month -> null percentages
        final decFuture = bloc.stream.where((s) => s is AnalyticsLoaded).first;
        bloc.add(LoadAnalyticsEvent('u1', DateTime(2026, 12, 1)));
        final decState = await decFuture as AnalyticsLoaded;

        expect(decState.previousMonthExpense, 0);
        expect(decState.expenseChangePercent, isNull);
        expect(decState.incomeChangePercent, isNull);

        // Empty month (June 2026) -> empty lists & zero totals
        final emptyFuture = bloc.stream
            .where((s) => s is AnalyticsLoaded)
            .first;
        bloc.add(LoadAnalyticsEvent('u1', DateTime(2026, 6, 1)));
        final emptyState = await emptyFuture as AnalyticsLoaded;

        expect(emptyState.expenses, isEmpty);
        expect(emptyState.incomes, isEmpty);
        expect(emptyState.totalExpense, 0);
        expect(emptyState.totalIncome, 0);

        await bloc.close();
      },
    );
  });

  group('Analytics & Comparative UI Widget Tests', () {
    testWidgets(
      'AnalyticsScreen toggles between Pengeluaran and Pemasukan tabs with real data',
      (tester) async {
        final fakeRepo = _FakeTransactionRepository([
          _trx(
            id: '1',
            amount: 1200000,
            type: 'expense',
            date: DateTime(2026, 12, 10),
            category: 'Makan & Minum',
          ),
          _trx(
            id: '2',
            amount: 7500000,
            type: 'income',
            date: DateTime(2026, 12, 1),
            category: 'Gaji Bulanan',
          ),
        ]);

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => BlocProvider(
              create: (_) =>
                  AnalyticsBloc(repository: fakeRepo)
                    ..add(LoadAnalyticsEvent('u1', DateTime(2026, 12, 1))),
              child: MaterialApp(
                theme: ThemeData.dark(),
                home: const AnalyticsScreen(autoLoad: false),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Analitik Keuangan'), findsOneWidget);
        expect(find.text('Makan & Minum'), findsWidgets);
        expect(find.text('Tren 6 Bulan Terakhir'), findsOneWidget);

        // Tap Pemasukan segment
        await tester.tap(find.text('Pemasukan').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Gaji Bulanan'), findsWidgets);
        expect(find.text('Rincian Pemasukan'), findsOneWidget);
      },
    );

    testWidgets(
      'ComparativeAnalysisScreen hides comparison percentage when previous month total is zero',
      (tester) async {
        final fakeRepo = _FakeTransactionRepository([
          _trx(
            id: '1',
            amount: 600000,
            type: 'expense',
            date: DateTime(2026, 12, 8),
            category: 'Belanja',
          ),
        ]);

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => BlocProvider(
              create: (_) =>
                  AnalysisBloc(transactionRepository: fakeRepo)
                    ..add(FetchAnalysisData('u1', DateTime(2026, 12, 1))),
              child: MaterialApp(
                theme: ThemeData.dark(),
                home: const ComparativeAnalysisScreen(),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Perbandingan Belum Tersedia'), findsOneWidget);
        expect(find.textContaining('100.0%'), findsNothing);
      },
    );
  });
}
