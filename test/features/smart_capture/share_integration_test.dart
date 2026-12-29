import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:cuan_track/core/services/receipt_analyzer_service.dart';
import 'package:cuan_track/core/services/share_receipt_service.dart';
import 'package:cuan_track/features/category/domain/entities/category_entity.dart';
import 'package:cuan_track/features/category/domain/repositories/category_repository.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_bloc.dart';
import 'package:cuan_track/features/payment_method/domain/entities/payment_method_entity.dart';
import 'package:cuan_track/features/payment_method/domain/repositories/payment_method_repository.dart';
import 'package:cuan_track/features/payment_method/presentation/bloc/payment_method_bloc.dart';
import 'package:cuan_track/features/transaction/presentation/bloc/add_transaction_bloc.dart';
import 'package:cuan_track/features/transaction/presentation/widgets/receipt_analysis_sheet.dart';
import 'package:cuan_track/features/home/domain/entities/transaction_entity.dart';
import 'package:cuan_track/features/home/domain/repositories/transaction_repository.dart';

class _StubTxRepo implements TransactionRepository {
  @override
  Future<void> addTransaction(TransactionEntity transaction) async {}
  @override
  Future<void> deleteTransaction(String id) async {}
  @override
  Future<List<TransactionEntity>> getAllTransactions(String userId) async => [];
  @override
  Future<Map<String, double>> getCurrentMonthExpenseChart(
    String userId,
  ) async => {};
  @override
  Future<double> getCurrentMonthExpenses(String userId) async => 0;
  @override
  Future<double> getCurrentMonthIncome(String userId) async => 0;
  @override
  Future<List<TransactionEntity>> getRecentTransactions(
    String userId, {
    int limit = 5,
  }) async => [];
  @override
  Future<double> getTotalBalance(String userId) async => 0;
  @override
  Future<List<TransactionEntity>> getTransactionsForMonth(
    String userId,
    DateTime month,
  ) async => [];
  @override
  Future<void> updateTransaction(TransactionEntity transaction) async {}
  @override
  Stream<void> watchTransactions(String userId) => const Stream.empty();
}

class _StubCatRepo implements CategoryRepository {
  @override
  Stream<List<CategoryEntity>> watchCategories(String userId) =>
      Stream.value(const []);
  @override
  Future<void> seedDefaultCategoriesIfEmpty(String userId) async {}
  @override
  Future<void> addCategory(CategoryEntity category) async {}
  @override
  Future<void> deleteCategory(String userId, String categoryId) async {}
  @override
  Future<void> updateCategory(CategoryEntity category) async {}
}

class _StubPmRepo implements PaymentMethodRepository {
  @override
  Stream<List<PaymentMethodEntity>> watchPaymentMethods(String userId) =>
      Stream.value(const []);
  @override
  Future<void> seedDefaultMethodsIfEmpty(String userId) async {}
  @override
  Future<void> addPaymentMethod(PaymentMethodEntity method) async {}
  @override
  Future<void> deletePaymentMethod(String userId, String methodId) async {}
  @override
  Future<void> updatePaymentMethod(PaymentMethodEntity method) async {}
}

class _FakePdfAnalyzer implements ReceiptAnalyzerService {
  String? receivedPath;

  @override
  Future<ReceiptAnalysisResult> analyzeReceiptImage({
    required String imagePath,
    List<String> availableIncomeCategories = const [],
    List<String> availableExpenseCategories = const [],
    List<String> availablePaymentMethods = const [],
  }) async {
    receivedPath = imagePath;
    return ReceiptAnalysisResult(
      isReceipt: true,
      type: 'expense',
      amount: 150000,
      title: 'Transfer BCA ke Budi',
      categorySuggestion: 'Transfer',
      paymentMethodSuggestion: 'BCA',
      date: DateTime(2026, 12, 28, 10, 15),
      notes: 'Bukti transfer PDF',
      confidence: 'high',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('id_ID', null);
  });

  group('Phase 4 — Android Share Integration, SHA-256 Dedup & PDF Support', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('cuan_share_test_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'supports JPEG, PNG, WEBP, PDF and rejects invalid extensions or empty files',
      () async {
        final service = ShareReceiptService(
          channel: const MethodChannel('test/share_formats'),
        );

        final jpg = File('${tempDir.path}/shared_receipt_1.jpg')
          ..writeAsBytesSync([1, 2, 3, 4]);
        final png = File('${tempDir.path}/shared_receipt_2.png')
          ..writeAsBytesSync([5, 6, 7, 8]);
        final webp = File('${tempDir.path}/shared_receipt_3.webp')
          ..writeAsBytesSync([9, 10, 11, 12]);
        final pdf = File('${tempDir.path}/shared_receipt_4.pdf')
          ..writeAsBytesSync([0x25, 0x50, 0x44, 0x46]);
        final invalid = File('${tempDir.path}/shared_receipt_5.txt')
          ..writeAsStringSync('hello');
        final empty = File('${tempDir.path}/shared_receipt_6.jpg')
          ..writeAsBytesSync([]);

        expect(
          await service.ingestFilePath(jpg.path, emitToStream: false),
          ShareIngestionStatus.accepted,
        );
        expect(
          await service.ingestFilePath(png.path, emitToStream: false),
          ShareIngestionStatus.accepted,
        );
        expect(
          await service.ingestFilePath(webp.path, emitToStream: false),
          ShareIngestionStatus.accepted,
        );
        expect(
          await service.ingestFilePath(pdf.path, emitToStream: false),
          ShareIngestionStatus.accepted,
        );
        expect(
          await service.ingestFilePath(invalid.path, emitToStream: false),
          ShareIngestionStatus.invalidFile,
        );
        expect(
          await service.ingestFilePath(empty.path, emitToStream: false),
          ShareIngestionStatus.invalidFile,
        );
        expect(
          await service.ingestFilePath(
            '${tempDir.path}/does_not_exist.jpg',
            emitToStream: false,
          ),
          ShareIngestionStatus.invalidFile,
        );

        // Invalid/empty managed temp files are cleaned automatically
        expect(invalid.existsSync(), isFalse);
        expect(empty.existsSync(), isFalse);

        final items = service.takeAllPendingDocuments();
        expect(items.length, 4);
        expect(items[0].mimeType, 'image/jpeg');
        expect(items[1].mimeType, 'image/png');
        expect(items[2].mimeType, 'image/webp');
        expect(items[3].mimeType, 'application/pdf');
        expect(items[3].isPdf, isTrue);

        // ReceiptAnalyzerService MIME detection matches PDF + images
        expect(
          ReceiptAnalyzerService.detectMimeType('nota.pdf'),
          'application/pdf',
        );
        expect(ReceiptAnalyzerService.detectMimeType('nota.png'), 'image/png');
        expect(
          ReceiptAnalyzerService.detectMimeType('nota.webp'),
          'image/webp',
        );
        expect(ReceiptAnalyzerService.detectMimeType('nota.jpg'), 'image/jpeg');
      },
    );

    test(
      'SHA-256 deduplication rejects identical shared bytes and deletes duplicate temp copy',
      () async {
        final service = ShareReceiptService(
          channel: const MethodChannel('test/share_dedup'),
        );

        final bytes = [11, 22, 33, 44, 55, 66, 77];
        final firstCopy = File('${tempDir.path}/shared_receipt_first.jpg')
          ..writeAsBytesSync(bytes);
        final secondCopy = File('${tempDir.path}/shared_receipt_second.jpg')
          ..writeAsBytesSync(bytes);

        final firstStatus = await service.ingestFilePath(
          firstCopy.path,
          emitToStream: false,
        );
        final secondStatus = await service.ingestFilePath(
          secondCopy.path,
          emitToStream: false,
        );

        expect(firstStatus, ShareIngestionStatus.accepted);
        expect(secondStatus, ShareIngestionStatus.duplicate);
        expect(firstCopy.existsSync(), isTrue);
        // Duplicate temp copy must be deleted immediately
        expect(secondCopy.existsSync(), isFalse);

        final queued = service.takeAllPendingDocuments();
        expect(queued.length, 1);
        expect(queued.first.path, firstCopy.path);
      },
    );

    test(
      'cold-start ACTION_SEND_MULTIPLE buffers pending items before login and warm-start emits to stream',
      () async {
        const channel = MethodChannel('test/share_lifecycle');
        final fileA = File('${tempDir.path}/shared_receipt_a.jpg')
          ..writeAsBytesSync([1, 3, 5, 7]);
        final fileB = File('${tempDir.path}/shared_receipt_b.pdf')
          ..writeAsBytesSync([0x25, 0x50, 0x44, 0x46, 0x2D]);

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              if (call.method == 'getInitialSharedFiles') {
                return <String>[fileA.path, fileB.path];
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });

        final service = ShareReceiptService(channel: channel);

        // Cold start before login: bootstrap buffers both files in pending queue
        await service.bootstrap();
        expect(service.hasPendingDocuments, isTrue);

        final first = service.takeNextPendingDocument();
        expect(first?.path, fileA.path);

        // Simulate PIN-lock deferral
        service.deferDocument(first!);
        final drained = service.takeAllPendingDocuments();
        expect(drained.map((e) => e.path).toList(), [fileA.path, fileB.path]);
        expect(service.hasPendingDocuments, isFalse);

        // Warm start: listener active -> emits directly without resetting app
        final fileC = File('${tempDir.path}/shared_receipt_c.png')
          ..writeAsBytesSync([2, 4, 6, 8]);
        final received = <SharedDocumentItem>[];
        final sub = service.onSharedDocument.listen(received.add);
        addTearDown(sub.cancel);

        final warmStatus = await service.ingestFilePath(
          fileC.path,
          emitToStream: true,
        );
        await Future<void>.delayed(Duration.zero);

        expect(warmStatus, ShareIngestionStatus.accepted);
        expect(received.length, 1);
        expect(received.first.path, fileC.path);
      },
    );

    testWidgets(
      'ReceiptAnalysisSheet renders PDF badge cleanly for shared PDF proof',
      (tester) async {
        final pdfFile = File('${tempDir.path}/shared_receipt_bca.pdf')
          ..writeAsBytesSync([0x25, 0x50, 0x44, 0x46]);
        final fakeAnalyzer = _FakePdfAnalyzer();
        final txRepo = _StubTxRepo();

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) => CategoryBloc(repository: _StubCatRepo()),
              ),
              BlocProvider(
                create: (_) => PaymentMethodBloc(repository: _StubPmRepo()),
              ),
              BlocProvider(
                create: (_) => AddTransactionBloc(repository: txRepo),
              ),
            ],
            child: ScreenUtilInit(
              designSize: const Size(412, 917),
              builder: (_, _) => MaterialApp(
                home: Scaffold(
                  body: ReceiptAnalysisSheet(
                    imagePath: pdfFile.path,
                    analyzerOverride: fakeAnalyzer,
                    autoLoad: false,
                    userIdOverride: 'u_pdf',
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(fakeAnalyzer.receivedPath, pdfFile.path);
        expect(
          find.byKey(const Key('receipt_pdf_preview_badge')),
          findsOneWidget,
        );
        expect(find.text('Transfer BCA ke Budi'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
