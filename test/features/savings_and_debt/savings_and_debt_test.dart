import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:cuan_track/features/debt/data/repositories/firestore_debt_repository_impl.dart';
import 'package:cuan_track/features/debt/domain/entities/debt_entity.dart';
import 'package:cuan_track/features/debt/presentation/bloc/debt_bloc.dart';
import 'package:cuan_track/features/debt/presentation/bloc/debt_event.dart';
import 'package:cuan_track/features/debt/presentation/pages/add_debt_screen.dart';
import 'package:cuan_track/features/debt/presentation/pages/debt_screen.dart';
import 'package:cuan_track/features/debt/presentation/pages/installment_detail_screen.dart';
import 'package:cuan_track/features/savings/data/repositories/firestore_savings_repository_impl.dart';
import 'package:cuan_track/features/savings/domain/entities/savings_category_entity.dart';
import 'package:cuan_track/features/savings/domain/entities/savings_goal_entity.dart';
import 'package:cuan_track/features/savings/domain/entities/savings_history_entity.dart';
import 'package:cuan_track/features/savings/domain/repositories/savings_category_repository.dart';
import 'package:cuan_track/features/savings/presentation/bloc/savings_bloc.dart';
import 'package:cuan_track/features/savings/presentation/bloc/savings_category_bloc.dart';
import 'package:cuan_track/features/savings/presentation/bloc/savings_category_event.dart';
import 'package:cuan_track/features/savings/presentation/bloc/savings_event.dart';
import 'package:cuan_track/features/savings/presentation/pages/add_savings_goal_screen.dart';
import 'package:cuan_track/features/savings/presentation/pages/savings_screen.dart';
import 'package:cuan_track/features/savings/presentation/widgets/add_savings_category_sheet.dart';

class _FakeSavingsRepo implements FirestoreSavingsRepositoryImpl {
  final List<SavingsGoalEntity> goals;
  final List<SavingsHistoryEntity> history;
  final List<SavingsGoalEntity> addedGoals = [];
  final List<SavingsGoalEntity> updatedGoals = [];
  final List<String> deletedGoalIds = [];
  final List<Map<String, dynamic>> fundDeposits = [];

  _FakeSavingsRepo({this.goals = const [], this.history = const []});

  @override
  FirebaseFirestore get firestore => throw UnimplementedError();

  @override
  Stream<List<SavingsGoalEntity>> watchSavingsGoals(String userId) =>
      Stream.value(goals);

  @override
  Stream<List<SavingsHistoryEntity>> watchSavingsHistory(String userId) =>
      Stream.value(history);

  @override
  Future<void> addSavingsGoal(String userId, SavingsGoalEntity goal) async {
    addedGoals.add(goal);
  }

  @override
  Future<void> updateSavingsGoal(String userId, SavingsGoalEntity goal) async {
    updatedGoals.add(goal);
  }

  @override
  Future<void> deleteSavingsGoal(String userId, String goalId) async {
    deletedGoalIds.add(goalId);
  }

  @override
  Future<void> addFundsToGoal(
    String userId,
    String goalId,
    double amount,
  ) async {
    fundDeposits.add({'userId': userId, 'goalId': goalId, 'amount': amount});
  }
}

class _FakeSavingsCategoryRepo implements SavingsCategoryRepository {
  final List<SavingsCategoryEntity> categories;
  final List<SavingsCategoryEntity> added = [];
  final List<SavingsCategoryEntity> updated = [];

  _FakeSavingsCategoryRepo(this.categories);

  @override
  Stream<List<SavingsCategoryEntity>> getSavingsCategories(String userId) =>
      Stream.value(categories);

  @override
  Future<void> addSavingsCategory(SavingsCategoryEntity category) async {
    added.add(category);
  }

  @override
  Future<void> updateSavingsCategory(SavingsCategoryEntity category) async {
    updated.add(category);
  }

  @override
  Future<void> deleteSavingsCategory(String userId, String categoryId) async {}
}

class _FakeDebtRepo implements FirestoreDebtRepositoryImpl {
  final List<DebtEntity> debts;
  final List<DebtEntity> addedDebts = [];
  final List<DebtEntity> updatedDebts = [];
  final List<String> deletedIds = [];
  final List<Map<String, dynamic>> payments = [];
  final List<Map<String, dynamic>> toggledMonths = [];

  _FakeDebtRepo({this.debts = const []});

  @override
  FirebaseFirestore get firestore => throw UnimplementedError();

  @override
  Stream<List<DebtEntity>> watchDebts(String userId) => Stream.value(debts);

  @override
  Future<void> addDebt(String userId, DebtEntity debt) async {
    addedDebts.add(debt);
  }

  @override
  Future<void> updateDebt(String userId, DebtEntity debt) async {
    updatedDebts.add(debt);
  }

  @override
  Future<void> deleteDebt(String userId, String debtId) async {
    deletedIds.add(debtId);
  }

  @override
  Future<void> addPaymentToDebt(
    String userId,
    String debtId,
    double amount,
  ) async {
    payments.add({'userId': userId, 'debtId': debtId, 'amount': amount});
  }

  @override
  Future<void> toggleInstallmentMonth(
    String userId,
    String debtId,
    int monthIndex,
    bool isPaid,
    double monthlyAmount,
  ) async {
    toggledMonths.add({
      'userId': userId,
      'debtId': debtId,
      'monthIndex': monthIndex,
      'isPaid': isPaid,
      'monthlyAmount': monthlyAmount,
    });
  }
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('id_ID', null);
  });

  group('Savings UI & Flow Tests', () {
    testWidgets(
      'SavingsScreen renders empty state and populated goals progress',
      (tester) async {
        // 1) Empty state
        final emptyRepo = _FakeSavingsRepo();
        final catRepo = _FakeSavingsCategoryRepo([]);

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (_) =>
                      SavingsBloc(repository: emptyRepo)
                        ..add(const LoadSavingsGoals('u1')),
                ),
                BlocProvider(
                  create: (_) =>
                      SavingsCategoryBloc(catRepo)
                        ..add(const LoadSavingsCategories('u1')),
                ),
              ],
              child: MaterialApp(
                key: UniqueKey(),
                theme: ThemeData.dark(),
                home: const SavingsScreen(
                  autoLoad: false,
                  userIdOverride: 'u1',
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Tabungan & Target'), findsOneWidget);
        expect(find.text('Belum ada target tabungan'), findsOneWidget);

        // 2) Populated goals with 70% progress
        final filledRepo = _FakeSavingsRepo(
          goals: [
            SavingsGoalEntity(
              id: 'g1',
              title: 'Dana Darurat',
              targetAmount: 10000000,
              currentAmount: 7000000,
              deadline: DateTime(2027, 6, 1),
              categoryId: 'sc1',
              categoryName: 'Keamanan',
              categoryIconName: 'savings',
              categoryColorHex: '0xFF10B981',
            ),
          ],
          history: [
            SavingsHistoryEntity(
              id: 'h1',
              goalId: 'g1',
              goalTitle: 'Dana Darurat',
              amount: 500000,
              date: DateTime(2026, 12, 20, 10, 0),
            ),
          ],
        );

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MultiBlocProvider(
              key: UniqueKey(),
              providers: [
                BlocProvider(
                  create: (_) =>
                      SavingsBloc(repository: filledRepo)
                        ..add(const LoadSavingsGoals('u1')),
                ),
                BlocProvider(
                  create: (_) =>
                      SavingsCategoryBloc(catRepo)
                        ..add(const LoadSavingsCategories('u1')),
                ),
              ],
              child: MaterialApp(
                key: UniqueKey(),
                theme: ThemeData.dark(),
                home: const SavingsScreen(
                  autoLoad: false,
                  userIdOverride: 'u1',
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Dana Darurat'), findsOneWidget);
        expect(find.text('70%'), findsWidgets);
      },
    );

    testWidgets(
      'AddSavingsGoalScreen validates empty fields and preserves ID on edit without creating new doc',
      (tester) async {
        final savingsRepo = _FakeSavingsRepo();
        final catRepo = _FakeSavingsCategoryRepo([
          SavingsCategoryEntity(
            id: 'sc1',
            userId: 'u1',
            name: 'Liburan',
            iconName: 'travel',
            colorHex: '0xFF3B82F6',
          ),
        ]);

        // 1) Empty form validation
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (_) => SavingsBloc(repository: savingsRepo),
                ),
                BlocProvider(
                  create: (_) =>
                      SavingsCategoryBloc(catRepo)
                        ..add(const LoadSavingsCategories('u1')),
                ),
              ],
              child: MaterialApp(
                key: UniqueKey(),
                theme: ThemeData.dark(),
                home: const AddSavingsGoalScreen(
                  autoLoad: false,
                  userIdOverride: 'u1',
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(find.text('Simpan Target'));
        await tester.pump();
        expect(find.text('Nama target wajib diisi'), findsOneWidget);
        expect(savingsRepo.addedGoals, isEmpty);

        // 2) Edit mode: preserves existing ID & currentAmount, never calls addSavingsGoal
        final existing = SavingsGoalEntity(
          id: 'goal_77',
          title: 'Laptop Kerja',
          targetAmount: 15000000,
          currentAmount: 5000000,
          deadline: DateTime(2027, 8, 1),
          categoryId: 'sc1',
          categoryName: 'Liburan',
          categoryIconName: 'travel',
          categoryColorHex: '0xFF3B82F6',
        );

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (_) => SavingsBloc(repository: savingsRepo),
                ),
                BlocProvider(
                  create: (_) =>
                      SavingsCategoryBloc(catRepo)
                        ..add(const LoadSavingsCategories('u1')),
                ),
              ],
              child: MaterialApp(
                key: UniqueKey(),
                theme: ThemeData.dark(),
                home: AddSavingsGoalScreen(
                  goal: existing,
                  autoLoad: false,
                  userIdOverride: 'u1',
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(find.text('Simpan Perubahan'));
        await tester.pump();

        expect(savingsRepo.addedGoals, isEmpty);
        expect(savingsRepo.updatedGoals.length, 1);
        expect(savingsRepo.updatedGoals.first.id, 'goal_77');
        expect(savingsRepo.updatedGoals.first.currentAmount, 5000000);
      },
    );

    testWidgets('AddSavingsCategorySheet saves new category with chosen icon', (
      tester,
    ) async {
      final catRepo = _FakeSavingsCategoryRepo([]);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(412, 917),
          builder: (context, _) => BlocProvider(
            create: (_) => SavingsCategoryBloc(catRepo),
            child: MaterialApp(
              theme: ThemeData.dark(),
              home: const Scaffold(
                body: AddSavingsCategorySheet(userIdOverride: 'u1'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'Pendidikan');
      await tester.tap(find.byIcon(Icons.school));
      await tester.pump();

      await tester.ensureVisible(find.text('Simpan Tujuan'));
      await tester.tap(find.text('Simpan Tujuan'));
      await tester.pump();

      expect(catRepo.added.length, 1);
      expect(catRepo.added.first.name, 'Pendidikan');
      expect(catRepo.added.first.iconName, 'education');
    });
  });

  group('Debt & Installment UI & Flow Tests', () {
    testWidgets(
      'DebtScreen renders empty state and accurate remaining debt calculation',
      (tester) async {
        // 1) Empty state
        final emptyRepo = _FakeDebtRepo();
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => BlocProvider(
              create: (_) =>
                  DebtBloc(repository: emptyRepo)..add(const LoadDebts('u1')),
              child: MaterialApp(
                key: UniqueKey(),
                theme: ThemeData.dark(),
                home: const DebtScreen(autoLoad: false, userIdOverride: 'u1'),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Belum ada catatan hutang'), findsOneWidget);

        // 2) Populated debt: total 6,000,000 - paid 2,000,000 = remaining 4,000,000
        final filledRepo = _FakeDebtRepo(
          debts: [
            DebtEntity(
              id: 'd1',
              personName: 'Bank BRI',
              title: 'Cicilan Motor',
              type: 'hutang',
              amount: 6000000,
              paidAmount: 2000000,
              dueDate: DateTime(2027, 12, 1),
              startDate: DateTime(2026, 10, 1),
              isInstallment: true,
              totalMonths: 6,
              paidInstallmentMonths: const [0, 1],
              monthlyPayment: 1000000,
            ),
          ],
        );

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => BlocProvider(
              key: UniqueKey(),
              create: (_) =>
                  DebtBloc(repository: filledRepo)..add(const LoadDebts('u1')),
              child: MaterialApp(
                key: UniqueKey(),
                theme: ThemeData.dark(),
                home: const DebtScreen(autoLoad: false, userIdOverride: 'u1'),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Cicilan Motor'), findsOneWidget);
        expect(find.text('Rp 4.000.000'), findsWidgets);
        expect(find.text('Rp 2.000.000'), findsWidgets);
        expect(find.text('Rp 6.000.000'), findsWidgets);
      },
    );

    testWidgets(
      'AddDebtScreen Batal writes nothing and edit updates existing ID without duplicating',
      (tester) async {
        final existingDebt = DebtEntity(
          id: 'debt_99',
          personName: 'Budi',
          title: 'Pinjaman Usaha',
          type: 'hutang',
          amount: 3000000,
          paidAmount: 1000000,
          dueDate: DateTime(2027, 5, 1),
        );
        final debtRepo = _FakeDebtRepo(debts: [existingDebt]);

        // 1) Tap Batal -> zero writes
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => BlocProvider(
              create: (_) => DebtBloc(repository: debtRepo),
              child: MaterialApp(
                key: UniqueKey(),
                theme: ThemeData.dark(),
                home: AddDebtScreen(debt: existingDebt, userIdOverride: 'u1'),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.text('Batal'));
        await tester.pump();
        expect(debtRepo.updatedDebts, isEmpty);
        expect(debtRepo.addedDebts, isEmpty);

        // 2) Tap Simpan Perubahan -> updates exact existing ID, never calls addDebt
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => BlocProvider(
              create: (_) => DebtBloc(repository: debtRepo),
              child: MaterialApp(
                key: UniqueKey(),
                theme: ThemeData.dark(),
                home: AddDebtScreen(debt: existingDebt, userIdOverride: 'u1'),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.text('Simpan Perubahan'));
        await tester.pump();

        expect(debtRepo.addedDebts, isEmpty);
        expect(debtRepo.updatedDebts.length, 1);
        expect(debtRepo.updatedDebts.first.id, 'debt_99');
        expect(debtRepo.updatedDebts.first.paidAmount, 1000000);
      },
    );

    testWidgets(
      'InstallmentDetailScreen requires confirmation before toggling payment and preserves existing flow',
      (tester) async {
        final debt = DebtEntity(
          id: 'inst_1',
          personName: 'Leasing',
          title: 'Cicilan Laptop',
          type: 'hutang',
          amount: 3000000,
          paidAmount: 1000000,
          dueDate: DateTime(2027, 3, 1),
          startDate: DateTime(2027, 1, 1),
          isInstallment: true,
          totalMonths: 3,
          paidInstallmentMonths: const [0],
          monthlyPayment: 1000000,
        );
        final debtRepo = _FakeDebtRepo(debts: [debt]);

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => BlocProvider(
              create: (_) =>
                  DebtBloc(repository: debtRepo)..add(const LoadDebts('u1')),
              child: MaterialApp(
                theme: ThemeData.dark(),
                home: InstallmentDetailScreen(debt: debt, userId: 'u1'),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Cicilan Laptop'), findsOneWidget);
        expect(find.text('Rp 3.000.000'), findsOneWidget);
        expect(find.text('Rp 1.000.000'), findsWidgets);
        expect(find.text('Rp 2.000.000'), findsOneWidget);
        expect(find.text('LUNAS'), findsOneWidget);
        expect(find.text('BAYAR'), findsOneWidget);

        // Tap BAYAR (Februari) -> dialog opens; tap Batal -> zero writes
        await tester.ensureVisible(find.text('BAYAR'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('BAYAR'));
        await tester.pumpAndSettle();
        expect(find.text('Tandai Lunas'), findsOneWidget);
        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
        expect(debtRepo.toggledMonths, isEmpty);

        // Tap BAYAR again -> confirm Tandai Lunas -> dispatches ToggleInstallmentMonth
        await tester.ensureVisible(find.text('BAYAR'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('BAYAR'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tandai Lunas'));
        await tester.pumpAndSettle();

        expect(debtRepo.toggledMonths.length, 1);
        expect(debtRepo.toggledMonths.first['debtId'], 'inst_1');
        expect(debtRepo.toggledMonths.first['monthIndex'], 1);
        expect(debtRepo.toggledMonths.first['isPaid'], isTrue);
        expect(debtRepo.toggledMonths.first['monthlyAmount'], 1000000);
      },
    );

    test(
      '36-month installment math avoids %12 wrap-around, paidAmount drift, and premature paid-off',
      () {
        // Bank BRI scenario: principal 30,000,000, 36 x 912,700 = 32,857,200,
        // 12 paid months (0..11) with legacy drifted paidAmount (14,603,200) and duplicate index.
        final briDebt = DebtEntity(
          id: 'bri_36',
          personName: 'Fanes Setiawan',
          title: 'Bank BRI',
          type: 'hutang',
          amount: 30000000,
          paidAmount: 14603200,
          dueDate: DateTime(2026, 5, 10),
          startDate: DateTime(2026, 2, 10),
          isInstallment: true,
          totalMonths: 36,
          paidInstallmentMonths: const [
            0,
            1,
            2,
            3,
            4,
            5,
            6,
            7,
            8,
            9,
            10,
            11,
            11,
          ],
          monthlyPayment: 912700,
        );

        expect(briDebt.paidMonths, 12);
        expect(briDebt.effectiveTotalAmount, 32857200);
        expect(briDebt.effectivePaidAmount, 10952400);
        expect(briDebt.remainingAmount, 21904800);
        expect(briDebt.effectiveIsPaid, isFalse);

        // Paying months 13..16 sequentially must mark indices 12, 13, 14, 15 (no % 12 wrap!).
        var months = briDebt.normalizedPaidInstallmentMonths;
        var paid = briDebt.effectivePaidAmount;
        for (final expectedIndex in [12, 13, 14, 15]) {
          final res = FirestoreDebtRepositoryImpl.computeAddPaymentUpdate(
            currentPaidAmount: paid,
            totalAmount: briDebt.amount,
            isInstallment: true,
            totalMonths: 36,
            monthlyAmount: 912700,
            currentPaidMonths: months,
            paymentAmount: 912700,
          );
          expect(res.paidInstallmentMonths, contains(expectedIndex));
          months = res.paidInstallmentMonths!;
          paid = res.paidAmount;
        }
        expect(months.length, 16);
        expect(paid, 16 * 912700);

        // At month 33 (33 * 912,700 = 30,119,100 > raw principal 30,000,000),
        // must NOT be marked paid off while 3 months remain.
        final month33 =
            FirestoreDebtRepositoryImpl.computeToggleInstallmentUpdate(
              currentPaidAmount: 32 * 912700,
              totalAmount: 30000000,
              totalMonths: 36,
              monthlyAmount: 912700,
              currentPaidMonths: List.generate(32, (i) => i),
              monthIndex: 32,
              isPaid: true,
            );
        expect(month33.paidInstallmentMonths!.length, 33);
        expect(month33.paidAmount, 33 * 912700);
        expect(month33.isPaid, isFalse);

        // Idempotent re-toggling an already paid month must NOT double-add paidAmount.
        final duplicateToggle =
            FirestoreDebtRepositoryImpl.computeToggleInstallmentUpdate(
              currentPaidAmount: 14603200,
              totalAmount: 30000000,
              totalMonths: 36,
              monthlyAmount: 912700,
              currentPaidMonths: List.generate(12, (i) => i),
              monthIndex: 5,
              isPaid: true,
            );
        expect(duplicateToggle.paidInstallmentMonths!.length, 12);
        expect(duplicateToggle.paidAmount, 12 * 912700);
        expect(duplicateToggle.isPaid, isFalse);

        // Month 36 marks loan fully paid off.
        final month36 =
            FirestoreDebtRepositoryImpl.computeToggleInstallmentUpdate(
              currentPaidAmount: 35 * 912700,
              totalAmount: 30000000,
              totalMonths: 36,
              monthlyAmount: 912700,
              currentPaidMonths: List.generate(35, (i) => i),
              monthIndex: 35,
              isPaid: true,
            );
        expect(month36.paidInstallmentMonths!.length, 36);
        expect(month36.paidAmount, 32857200);
        expect(month36.isPaid, isTrue);
      },
    );

    testWidgets(
      'InstallmentDetailScreen displays accurate 36-month BRI totals without truncating monthly payment at 360dp @ 1.15x',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final briDebt = DebtEntity(
          id: 'bri_36',
          personName: 'Fanes Setiawan',
          title: 'Bank BRI',
          type: 'hutang',
          amount: 30000000,
          paidAmount: 14603200,
          dueDate: DateTime(2026, 5, 10),
          startDate: DateTime(2026, 2, 10),
          isInstallment: true,
          totalMonths: 36,
          paidInstallmentMonths: List.generate(12, (i) => i),
          monthlyPayment: 912700,
        );
        final debtRepo = _FakeDebtRepo(debts: [briDebt]);

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => BlocProvider(
              create: (_) =>
                  DebtBloc(repository: debtRepo)..add(const LoadDebts('u1')),
              child: MaterialApp(
                theme: ThemeData.light(),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: const TextScaler.linear(1.15)),
                  child: child!,
                ),
                home: InstallmentDetailScreen(debt: briDebt, userId: 'u1'),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Cicilan: Rp 912.700 / bln'), findsOneWidget);
        expect(find.text('Rp 32.857.200'), findsOneWidget);
        expect(find.text('Rp 10.952.400'), findsOneWidget);
        expect(find.text('Rp 21.904.800'), findsOneWidget);
        expect(
          find.text('12 dari 36 bulan lunas · Fanes Setiawan'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'DebtScreen renders large tens-of-millions installment card cleanly without overflow at 360dp @ 1.15x',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final briDebt = DebtEntity(
          id: 'bri_36',
          personName: 'Fanes Setiawan',
          title: 'Bank BRI',
          type: 'hutang',
          amount: 30000000,
          paidAmount: 14603200,
          dueDate: DateTime(2026, 5, 10),
          startDate: DateTime(2026, 2, 10),
          isInstallment: true,
          totalMonths: 36,
          paidInstallmentMonths: List.generate(12, (i) => i),
          monthlyPayment: 912700,
        );
        final debtRepo = _FakeDebtRepo(debts: [briDebt]);

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => BlocProvider(
              create: (_) =>
                  DebtBloc(repository: debtRepo)..add(const LoadDebts('u1')),
              child: MaterialApp(
                theme: ThemeData.light(),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: const TextScaler.linear(1.15)),
                  child: child!,
                ),
                home: const DebtScreen(autoLoad: false, userIdOverride: 'u1'),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Bank BRI'), findsOneWidget);
        expect(find.text('Rp 21.904.800'), findsWidgets);
        expect(find.text('Rp 10.952.400'), findsWidgets);
        expect(find.text('Rp 32.857.200'), findsWidgets);
        expect(find.text('Terbayar (12/36 bln)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
