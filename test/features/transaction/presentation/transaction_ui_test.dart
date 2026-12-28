import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:cuan_track/core/widgets/app_canvas_background.dart';
import 'package:cuan_track/core/widgets/fintech_components.dart';
import 'package:cuan_track/features/history/presentation/bloc/history_bloc.dart';
import 'package:cuan_track/features/history/presentation/bloc/history_event.dart';
import 'package:cuan_track/features/history/presentation/bloc/history_state.dart';
import 'package:cuan_track/features/history/presentation/pages/history_screen.dart';
import 'package:cuan_track/features/home/domain/entities/transaction_entity.dart';
import 'package:cuan_track/features/home/domain/repositories/transaction_repository.dart';
import 'package:cuan_track/features/transaction/presentation/bloc/action/transaction_action_bloc.dart';
import 'package:cuan_track/features/transaction/presentation/pages/transaction_detail_screen.dart';

class _StubTransactionRepository implements TransactionRepository {
  String? deletedId;
  List<TransactionEntity> monthlyTransactions = [];
  List<TransactionEntity> allTransactions = [];

  @override
  Future<void> deleteTransaction(String id) async {
    deletedId = id;
  }

  @override
  Future<void> addTransaction(TransactionEntity transaction) =>
      throw UnimplementedError();

  @override
  Future<List<TransactionEntity>> getAllTransactions(String userId) async =>
      allTransactions;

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
  ) async => monthlyTransactions;

  @override
  Future<void> updateTransaction(TransactionEntity transaction) =>
      throw UnimplementedError();

  @override
  Stream<void> watchTransactions(String userId) => const Stream.empty();
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('id_ID', null);
  });

  group('TransactionEntity compatibility & TransactionDetailScreen', () {
    test(
      'preserves enc:v1 encryption format and reads legacy unencrypted maps',
      () {
        final entity = TransactionEntity(
          id: 'trx_1',
          userId: 'user_1',
          title: 'Makan Siang',
          amount: 45000,
          type: 'expense',
          categoryId: 'cat_food',
          categoryName: 'Makanan & Minuman',
          paymentMethodId: 'pm_cash',
          date: DateTime(2026, 12, 27, 12, 15),
          notes: 'Nasi padang',
        );

        final encoded = entity.toMap();
        expect(encoded['title'].toString().startsWith('enc:v1:'), isTrue);
        expect(encoded['amount'].toString().startsWith('enc:v1:'), isTrue);
        expect(
          encoded['categoryName'].toString().startsWith('enc:v1:'),
          isTrue,
        );
        expect(encoded['notes'].toString().startsWith('enc:v1:'), isTrue);
        expect(encoded['userId'], 'user_1');
        expect(encoded['type'], 'expense');

        final firestoreMap = Map<String, dynamic>.from(encoded)
          ..['date'] = Timestamp.fromDate(encoded['date'] as DateTime);
        final decoded = TransactionEntity.fromMap(firestoreMap, 'trx_1');
        expect(decoded.id, 'trx_1');
        expect(decoded.title, 'Makan Siang');
        expect(decoded.amount, 45000);
        expect(decoded.categoryName, 'Makanan & Minuman');
        expect(decoded.notes, 'Nasi padang');

        // Legacy plaintext Firestore document remains readable
        final legacyDoc = {
          'userId': 'user_1',
          'title': 'Gaji Lama',
          'amount': 5000000,
          'type': 'income',
          'categoryId': 'cat_salary',
          'categoryName': 'Gaji',
          'paymentMethodId': 'pm_bank',
          'date': Timestamp.fromDate(DateTime(2025, 1, 1)),
          'notes': 'Legacy record',
        };
        final decodedLegacy = TransactionEntity.fromMap(legacyDoc, 'legacy_1');
        expect(decodedLegacy.title, 'Gaji Lama');
        expect(decodedLegacy.amount, 5000000);
        expect(decodedLegacy.categoryName, 'Gaji');
        expect(decodedLegacy.notes, 'Legacy record');
      },
    );

    testWidgets(
      'TransactionDetailScreen renders real transaction fields and delete confirmation dialog',
      (tester) async {
        final stubRepo = _StubTransactionRepository();
        final trx = TransactionEntity(
          id: 'trx_99',
          userId: 'user_1',
          title: 'Belanja Supermarket',
          amount: 185000,
          type: 'expense',
          categoryId: 'cat_shop',
          categoryName: 'Belanja',
          paymentMethodId: 'pm_1',
          date: DateTime(2026, 12, 27, 14, 30),
          notes: 'Kebutuhan bulanan',
        );

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => BlocProvider(
              create: (_) => TransactionActionBloc(repository: stubRepo),
              child: MaterialApp(
                theme: ThemeData.dark(),
                home: TransactionDetailScreen(transaction: trx),
              ),
            ),
          ),
        );

        expect(find.byType(AppCanvasBackground), findsOneWidget);
        expect(find.byType(FintechHeroCard), findsOneWidget);
        expect(find.byType(FintechCard), findsNothing);
        expect(find.text('Detail Transaksi'), findsOneWidget);
        expect(find.text('Belanja Supermarket'), findsOneWidget);
        expect(find.text('Belanja'), findsOneWidget);
        expect(find.text('Kebutuhan bulanan'), findsOneWidget);
        expect(find.text('Edit Transaksi'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.delete_outline_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Hapus Transaksi'), findsOneWidget);

        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
        expect(stubRepo.deletedId, isNull);
      },
    );

    testWidgets(
      'HistoryScreen recovers automatically when HistoryBloc holds AllTimeHistoryLoaded instead of showing blank screen',
      (tester) async {
        final trx = TransactionEntity(
          id: 'trx_hist_1',
          userId: 'user_1',
          title: 'Gaji Desember',
          amount: 5350000,
          type: 'income',
          categoryId: 'cat_salary',
          categoryName: 'Gaji',
          paymentMethodId: 'pm_bank',
          date: DateTime.now(),
          notes: 'Gaji bulanan',
        );
        final stubRepo = _StubTransactionRepository()
          ..monthlyTransactions = [trx]
          ..allTransactions = [trx];
        final historyBloc = HistoryBloc(repository: stubRepo);
        addTearDown(historyBloc.close);

        // Simulate another screen leaving shared HistoryBloc in AllTimeHistoryLoaded
        historyBloc.add(const LoadAllTimeTransactionsEvent('user_1'));
        await tester.pump();
        await tester.pump();
        expect(historyBloc.state, isA<AllTimeHistoryLoaded>());

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => BlocProvider.value(
              value: historyBloc,
              child: const MaterialApp(
                home: HistoryScreen(userIdOverride: 'user_1'),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Riwayat Transaksi'), findsOneWidget);
        expect(find.text('Gaji Desember'), findsOneWidget);

        // Even if AllTimeHistoryLoaded is emitted again while mounted,
        // HistoryScreen must recover instead of returning SizedBox.shrink().
        historyBloc.add(const LoadAllTimeTransactionsEvent('user_1'));
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));

        expect(historyBloc.state, isA<HistoryLoaded>());
        expect(find.text('Gaji Desember'), findsOneWidget);
      },
    );
  });
}
