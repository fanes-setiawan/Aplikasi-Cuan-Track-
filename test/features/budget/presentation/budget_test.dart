import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:cuan_track/features/budget/domain/entities/budget_entity.dart';
import 'package:cuan_track/features/budget/domain/repositories/budget_repository.dart';
import 'package:cuan_track/features/budget/presentation/bloc/add_budget_bloc.dart';
import 'package:cuan_track/features/budget/presentation/bloc/budget_bloc.dart';
import 'package:cuan_track/features/budget/presentation/bloc/budget_event.dart';
import 'package:cuan_track/features/budget/presentation/bloc/edit_budget_bloc.dart';
import 'package:cuan_track/features/budget/presentation/pages/add_budget_screen.dart';
import 'package:cuan_track/features/budget/presentation/pages/budget_screen.dart';
import 'package:cuan_track/features/budget/presentation/pages/edit_budget_screen.dart';
import 'package:cuan_track/features/category/domain/entities/category_entity.dart';
import 'package:cuan_track/features/category/domain/repositories/category_repository.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_bloc.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_event.dart';
import 'package:cuan_track/features/home/domain/entities/transaction_entity.dart';
import 'package:cuan_track/features/home/domain/repositories/transaction_repository.dart';

class _FakeBudgetRepository implements BudgetRepository {
  final List<BudgetEntity> budgets;
  final List<BudgetEntity> addedBudgets = [];
  final List<BudgetEntity> updatedBudgets = [];
  final List<String> deletedIds = [];

  _FakeBudgetRepository(this.budgets);

  @override
  Future<void> addBudget(BudgetEntity budget) async {
    addedBudgets.add(budget);
  }

  @override
  Future<void> updateBudget(BudgetEntity budget) async {
    updatedBudgets.add(budget);
  }

  @override
  Future<void> deleteBudget(String userId, String budgetId) async {
    deletedIds.add(budgetId);
  }

  @override
  Future<List<BudgetEntity>> getBudgets(String userId) async => budgets;

  @override
  Stream<List<BudgetEntity>> watchBudgets(String userId) =>
      Stream.value(budgets);
}

class _FakeCategoryRepository implements CategoryRepository {
  final List<CategoryEntity> categories;

  _FakeCategoryRepository(this.categories);

  @override
  Stream<List<CategoryEntity>> watchCategories(String userId) =>
      Stream.value(categories);

  @override
  Future<void> seedDefaultCategoriesIfEmpty(String userId) async {}

  @override
  Future<void> addCategory(CategoryEntity category) async {}

  @override
  Future<void> deleteCategory(String userId, String categoryId) async {}

  @override
  Future<void> updateCategory(CategoryEntity category) async {}
}

class _FakeTransactionRepository implements TransactionRepository {
  final List<TransactionEntity> transactions;

  _FakeTransactionRepository(this.transactions);

  @override
  Future<List<TransactionEntity>> getTransactionsForMonth(
    String userId,
    DateTime month,
  ) async => transactions;

  @override
  Stream<void> watchTransactions(String userId) => const Stream.empty();

  @override
  Future<void> addTransaction(TransactionEntity transaction) =>
      throw UnimplementedError();

  @override
  Future<void> deleteTransaction(String id) => throw UnimplementedError();

  @override
  Future<List<TransactionEntity>> getAllTransactions(String userId) =>
      throw UnimplementedError();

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

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('id_ID', null);
  });

  final sampleCategories = [
    const CategoryEntity(
      id: 'cat_food',
      userId: 'u1',
      name: 'Makanan & Minuman',
      iconName: 'food',
      colorHex: '#10B981',
      type: 'expense',
    ),
    const CategoryEntity(
      id: 'cat_trans',
      userId: 'u1',
      name: 'Transportasi',
      iconName: 'transport',
      colorHex: '#3B82F6',
      type: 'expense',
    ),
  ];

  group('BudgetScreen Widget Tests', () {
    testWidgets('renders empty state when user has no budgets', (tester) async {
      final budgetRepo = _FakeBudgetRepository([]);
      final trxRepo = _FakeTransactionRepository([]);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(412, 917),
          builder: (context, _) => BlocProvider(
            create: (_) => BudgetBloc(
              budgetRepository: budgetRepo,
              transactionRepository: trxRepo,
            )..add(const LoadBudgets('u1')),
            child: MaterialApp(
              theme: ThemeData.dark(),
              home: const BudgetScreen(autoLoad: false),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Anggaran'), findsOneWidget);
      expect(find.text('Belum ada anggaran'), findsOneWidget);
      expect(find.text('Buat Anggaran Baru'), findsOneWidget);
    });

    testWidgets(
      'renders normal progress and over-budget warning accurately from real data',
      (tester) async {
        final now = DateTime.now();
        final budgets = [
          BudgetEntity(
            id: 'b_food',
            userId: 'u1',
            categoryName: 'Makanan & Minuman',
            amount: 1000000,
            period: 'Bulanan',
            remindMe: true,
            createdAt: now,
          ),
          BudgetEntity(
            id: 'b_trans',
            userId: 'u1',
            categoryName: 'Transportasi',
            amount: 500000,
            period: 'Bulanan',
            remindMe: true,
            createdAt: now,
          ),
        ];
        final transactions = [
          TransactionEntity(
            id: 't1',
            userId: 'u1',
            title: 'Makan Bulanan',
            amount: 1250000, // 125% -> exceeds 1,000,000 budget!
            type: 'expense',
            categoryId: 'cat_food',
            categoryName: 'Makanan & Minuman',
            paymentMethodId: 'p1',
            date: now,
          ),
          TransactionEntity(
            id: 't2',
            userId: 'u1',
            title: 'Bensin',
            amount: 200000, // 40% -> normal
            type: 'expense',
            categoryId: 'cat_trans',
            categoryName: 'Transportasi',
            paymentMethodId: 'p1',
            date: now,
          ),
        ];

        final budgetRepo = _FakeBudgetRepository(budgets);
        final trxRepo = _FakeTransactionRepository(transactions);

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => BlocProvider(
              create: (_) => BudgetBloc(
                budgetRepository: budgetRepo,
                transactionRepository: trxRepo,
              )..add(const LoadBudgets('u1')),
              child: MaterialApp(
                theme: ThemeData.dark(),
                home: const BudgetScreen(autoLoad: false),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Makanan & Minuman'), findsOneWidget);
        expect(find.text('Transportasi'), findsOneWidget);
        expect(find.text('125%'), findsOneWidget);
        expect(find.text('40%'), findsOneWidget);
        expect(find.text('Melebihi batas'), findsOneWidget);
        expect(find.text('Aman'), findsOneWidget);
        expect(find.text('Tetap hemat!'), findsOneWidget);
      },
    );
  });

  group('AddBudgetScreen & EditBudgetScreen Tests', () {
    testWidgets(
      'AddBudgetScreen blocks zero amount and saves valid budget with exact fields',
      (tester) async {
        final budgetRepo = _FakeBudgetRepository([]);
        final catRepo = _FakeCategoryRepository(sampleCategories);

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (_) => AddBudgetBloc(budgetRepository: budgetRepo),
                ),
                BlocProvider(
                  create: (_) =>
                      CategoryBloc(repository: catRepo)
                        ..add(const LoadCategories('u1')),
                ),
              ],
              child: MaterialApp(
                theme: ThemeData.dark(),
                home: const AddBudgetScreen(
                  autoLoad: false,
                  userIdOverride: 'u1',
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Attempt save with 0 -> must be rejected
        await tester.tap(find.text('Simpan Anggaran'));
        await tester.pump();
        expect(budgetRepo.addedBudgets, isEmpty);
        expect(find.text('Nominal anggaran tidak boleh nol'), findsOneWidget);

        // Enter 500000 via numeric keypad: '5' + '0' + '0' + '000'
        await tester.tap(find.text('5'));
        await tester.pump();
        await tester.tap(find.text('0').last);
        await tester.tap(find.text('0').last);
        await tester.tap(find.text('000'));
        await tester.pump();
        expect(find.text('500.000'), findsOneWidget);

        await tester.tap(find.text('Simpan Anggaran'));
        await tester.pump();

        expect(budgetRepo.addedBudgets.length, 1);
        expect(budgetRepo.addedBudgets.first.amount, 500000);
        expect(budgetRepo.addedBudgets.first.categoryName, 'Makanan & Minuman');
        expect(budgetRepo.addedBudgets.first.period, 'Bulanan');
        expect(budgetRepo.addedBudgets.first.userId, 'u1');
      },
    );

    testWidgets(
      'EditBudgetScreen displays old data, Batal writes nothing, and Simpan Perubahan updates same ID without creating new doc',
      (tester) async {
        final createdAt = DateTime(2026, 11, 1);
        final existing = BudgetEntity(
          id: 'budget_42',
          userId: 'u1',
          categoryName: 'Transportasi',
          amount: 1200000,
          period: 'Bulanan',
          remindMe: true,
          createdAt: createdAt,
        );
        final budgetRepo = _FakeBudgetRepository([existing]);
        final catRepo = _FakeCategoryRepository(sampleCategories);

        // 1) Verify Batal does NOT modify anything
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (_) => EditBudgetBloc(budgetRepository: budgetRepo),
                ),
                BlocProvider(
                  create: (_) =>
                      CategoryBloc(repository: catRepo)
                        ..add(const LoadCategories('u1')),
                ),
              ],
              child: MaterialApp(
                key: UniqueKey(),
                theme: ThemeData.dark(),
                home: EditBudgetScreen(
                  budget: existing,
                  autoLoad: false,
                  userIdOverride: 'u1',
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('1.200.000'), findsOneWidget);
        expect(find.text('Transportasi'), findsWidgets);

        await tester.tap(find.text('Batal'));
        await tester.pump();
        expect(budgetRepo.updatedBudgets, isEmpty);
        expect(budgetRepo.addedBudgets, isEmpty);

        // 2) Verify Simpan Perubahan calls updateBudget with exact existing ID and never addBudget
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (_) => EditBudgetBloc(budgetRepository: budgetRepo),
                ),
                BlocProvider(
                  create: (_) =>
                      CategoryBloc(repository: catRepo)
                        ..add(const LoadCategories('u1')),
                ),
              ],
              child: MaterialApp(
                key: UniqueKey(),
                theme: ThemeData.dark(),
                home: EditBudgetScreen(
                  budget: existing,
                  autoLoad: false,
                  userIdOverride: 'u1',
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(find.text('Mingguan'));
        await tester.pump();
        await tester.tap(find.text('Simpan Perubahan'));
        await tester.pump();

        expect(budgetRepo.addedBudgets, isEmpty);
        expect(budgetRepo.updatedBudgets.length, 1);
        expect(budgetRepo.updatedBudgets.first.id, 'budget_42');
        expect(budgetRepo.updatedBudgets.first.userId, 'u1');
        expect(budgetRepo.updatedBudgets.first.amount, 1200000);
        expect(budgetRepo.updatedBudgets.first.period, 'Mingguan');
        expect(budgetRepo.updatedBudgets.first.createdAt, createdAt);
      },
    );
  });
}
