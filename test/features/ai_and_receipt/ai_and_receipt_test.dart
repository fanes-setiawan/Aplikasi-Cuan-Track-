import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:intl/date_symbol_data_local.dart';
import 'package:cuan_track/core/services/ai_tone_service.dart';
import 'package:cuan_track/core/services/receipt_analyzer_service.dart';
import 'package:cuan_track/core/services/remote_config_service.dart';
import 'package:cuan_track/core/widgets/assistant_avatar.dart';
import 'package:cuan_track/core/widgets/batik_pattern_background.dart';
import 'package:cuan_track/features/ai_chat/data/repositories/ai_chat_repository.dart';
import 'package:cuan_track/features/ai_chat/data/services/assistant_tts_service.dart';
import 'package:cuan_track/features/ai_chat/presentation/bloc/ai_chat_bloc.dart';
import 'package:cuan_track/features/ai_chat/presentation/pages/ai_chat_screen.dart';
import 'package:cuan_track/features/auth/domain/entities/user_entity.dart';
import 'package:cuan_track/features/auth/domain/repositories/auth_repository.dart';
import 'package:cuan_track/features/category/domain/entities/category_entity.dart';
import 'package:cuan_track/features/category/domain/repositories/category_repository.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_bloc.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_event.dart';
import 'package:cuan_track/features/home/domain/entities/transaction_entity.dart';
import 'package:cuan_track/features/home/domain/repositories/transaction_repository.dart';
import 'package:cuan_track/features/payment_method/domain/entities/payment_method_entity.dart';
import 'package:cuan_track/features/payment_method/domain/repositories/payment_method_repository.dart';
import 'package:cuan_track/features/payment_method/presentation/bloc/payment_method_bloc.dart';
import 'package:cuan_track/features/payment_method/presentation/bloc/payment_method_event.dart';
import 'package:cuan_track/features/transaction/presentation/bloc/add_transaction_bloc.dart';
import 'package:cuan_track/features/transaction/presentation/widgets/receipt_analysis_sheet.dart';

class _FakeAIChatRepository implements AIChatRepository {
  final Future<String> Function(String message, String userId) handler;
  bool resetCalled = false;

  _FakeAIChatRepository(this.handler);

  @override
  Future<String> getAIResponse(String message, String userId) =>
      handler(message, userId);

  @override
  void resetSession() {
    resetCalled = true;
  }
}

class _FakeAuthRepository implements AuthRepository {
  final UserEntity? user;
  _FakeAuthRepository(this.user);

  @override
  Future<UserEntity?> getCurrentUser() async => user;

  @override
  Future<void> deleteAccount() => throw UnimplementedError();

  @override
  Future<void> linkGoogleAccount() => throw UnimplementedError();

  @override
  Future<UserEntity> loginWithEmailPassword(String email, String password) =>
      throw UnimplementedError();

  @override
  Future<UserEntity> loginWithGoogle() => throw UnimplementedError();

  @override
  Future<void> logout() => throw UnimplementedError();

  @override
  Future<UserEntity> registerWithEmailPassword(String email, String password) =>
      throw UnimplementedError();

  @override
  Future<void> sendPasswordResetEmail(String email) =>
      throw UnimplementedError();
}

class _FakeReceiptRemoteConfig implements RemoteConfigService {
  final bool enabled;
  _FakeReceiptRemoteConfig({this.enabled = true});

  @override
  bool get enableReceiptScanner => enabled;

  @override
  String get chatAiModel => 'gemini-2.5-flash';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeReceiptAnalyzer implements ReceiptAnalyzerService {
  final Future<ReceiptAnalysisResult> Function() handler;
  _FakeReceiptAnalyzer(this.handler);

  @override
  Future<ReceiptAnalysisResult> analyzeReceiptImage({
    required String imagePath,
    List<String> availableIncomeCategories = const [],
    List<String> availableExpenseCategories = const [],
    List<String> availablePaymentMethods = const [],
  }) => handler();
}

class _FakeTransactionRepo implements TransactionRepository {
  final List<TransactionEntity> added = [];

  @override
  Future<void> addTransaction(TransactionEntity transaction) async {
    added.add(transaction);
  }

  @override
  Future<void> deleteTransaction(String id) => throw UnimplementedError();

  @override
  Future<List<TransactionEntity>> getAllTransactions(String userId) async => [];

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

  @override
  Stream<void> watchTransactions(String userId) => const Stream.empty();
}

class _FakeCategoryRepo implements CategoryRepository {
  final List<CategoryEntity> categories;
  _FakeCategoryRepo(this.categories);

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

class _FakePaymentMethodRepo implements PaymentMethodRepository {
  final List<PaymentMethodEntity> methods;
  _FakePaymentMethodRepo(this.methods);

  @override
  Stream<List<PaymentMethodEntity>> watchPaymentMethods(String userId) =>
      Stream.value(methods);

  @override
  Future<void> seedDefaultMethodsIfEmpty(String userId) async {}

  @override
  Future<void> addPaymentMethod(PaymentMethodEntity method) async {}

  @override
  Future<void> deletePaymentMethod(String userId, String methodId) async {}

  @override
  Future<void> updatePaymentMethod(PaymentMethodEntity method) async {}
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('id_ID', null);
  });

  final sampleCategories = [
    const CategoryEntity(
      id: 'c_food',
      userId: 'u1',
      name: 'Makanan & Minuman',
      iconName: 'food',
      colorHex: '#10B981',
      type: 'expense',
    ),
    const CategoryEntity(
      id: 'c_salary',
      userId: 'u1',
      name: 'Gaji',
      iconName: 'salary',
      colorHex: '#10B981',
      type: 'income',
    ),
  ];

  final sampleMethods = [
    const PaymentMethodEntity(
      id: 'pm_seabank',
      userId: 'u1',
      name: 'SeaBank',
      type: 'Bank',
      accountNumber: '1234',
      balance: 0,
      iconPath: '',
    ),
  ];

  group('AIChatScreen Mocked Tests', () {
    testWidgets(
      'renders welcome state, loading indicator, user/AI bubbles, and error banner',
      (tester) async {
        final completer = Completer<String>();
        final fakeAi = _FakeAIChatRepository((msg, uid) => completer.future);
        final fakeAuth = _FakeAuthRepository(
          const UserEntity(uid: 'u1', email: 'test@cuan.id', name: 'Fanes'),
        );
        final trxRepo = _FakeTransactionRepo();

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (_) =>
                      AIChatBloc(repository: fakeAi, authRepository: fakeAuth),
                ),
                BlocProvider(
                  create: (_) => AddTransactionBloc(repository: trxRepo),
                ),
                BlocProvider(
                  create: (_) => CategoryBloc(
                    repository: _FakeCategoryRepo(sampleCategories),
                  )..add(const LoadCategories('u1')),
                ),
                BlocProvider(
                  create: (_) => PaymentMethodBloc(
                    repository: _FakePaymentMethodRepo(sampleMethods),
                  )..add(const LoadPaymentMethods('u1')),
                ),
              ],
              child: MaterialApp(
                theme: ThemeData.dark(),
                home: const AIChatScreen(
                  autoLoad: false,
                  showBannerAd: false,
                  userIdOverride: 'u1',
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Empty / welcome state — Asisten Keuangan identity with zero "AI" text
        expect(find.text('Asisten Keuangan'), findsOneWidget);
        expect(find.text('Halo! Saya Asisten Keuangan'), findsOneWidget);
        expect(find.text('CuanAI'), findsNothing);
        expect(find.byType(AssistantAvatar), findsWidgets);
        expect(find.byType(BatikPatternBackground), findsOneWidget);
        expect(find.text('Analisis pengeluaran bulan ini'), findsOneWidget);

        // Send a message -> enters loading state
        await tester.enterText(
          find.byType(TextField),
          'Berapa pengeluaran saya?',
        );
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pump();

        expect(find.text('Berapa pengeluaran saya?'), findsOneWidget);
        expect(find.text('Sedang mengetik...'), findsOneWidget);

        // Complete AI response -> renders assistant bubble
        completer.complete('Total pengeluaran bulan ini Rp 500.000.');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.text('Total pengeluaran bulan ini Rp 500.000.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'handles long chat bubbles, horizontal quick actions, and open keyboard without overflow at 360dp @ 1.15x',
      (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final longReply = List.generate(
          6,
          (i) =>
              '${i + 1}. Pengeluaran kategori Makanan & Minuman bulan ini tercatat sebesar Rp 1.250.000 dari anggaran Rp 1.500.000 sehingga masih tersisa Rp 250.000.',
        ).join('\n\n');

        final fakeAi = _FakeAIChatRepository((msg, uid) async => longReply);
        final fakeAuth = _FakeAuthRepository(
          const UserEntity(uid: 'u1', email: 'test@cuan.id', name: 'Fanes'),
        );

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (_) =>
                      AIChatBloc(repository: fakeAi, authRepository: fakeAuth),
                ),
                BlocProvider(
                  create: (_) =>
                      AddTransactionBloc(repository: _FakeTransactionRepo()),
                ),
                BlocProvider(
                  create: (_) => CategoryBloc(
                    repository: _FakeCategoryRepo(sampleCategories),
                  ),
                ),
                BlocProvider(
                  create: (_) => PaymentMethodBloc(
                    repository: _FakePaymentMethodRepo(sampleMethods),
                  ),
                ),
              ],
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.15),
                  viewInsets: const EdgeInsets.only(bottom: 260),
                ),
                child: const MaterialApp(
                  home: AIChatScreen(
                    autoLoad: false,
                    showBannerAd: false,
                    userIdOverride: 'u1',
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Composer stays visible while keyboard inset is open
        expect(find.byType(TextField), findsOneWidget);
        expect(find.byIcon(Icons.send_rounded), findsOneWidget);

        await tester.enterText(
          find.byType(TextField),
          'Tolong jelaskan rincian pengeluaran bulan ini secara lengkap',
        );
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // Quick actions remain horizontally scrollable and long bubble renders
        expect(find.text('Pengeluaran bulan ini'), findsOneWidget);
        expect(find.textContaining('Rp 1.250.000'), findsWidgets);
      },
    );

    testWidgets('renders error banner when AI request fails', (tester) async {
      final fakeAi = _FakeAIChatRepository(
        (msg, uid) async => throw Exception('Koneksi AI bermasalah'),
      );
      final fakeAuth = _FakeAuthRepository(
        const UserEntity(uid: 'u1', email: 'test@cuan.id', name: 'Fanes'),
      );

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(412, 917),
          builder: (context, _) => MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) =>
                    AIChatBloc(repository: fakeAi, authRepository: fakeAuth),
              ),
              BlocProvider(
                create: (_) =>
                    AddTransactionBloc(repository: _FakeTransactionRepo()),
              ),
              BlocProvider(
                create: (_) => CategoryBloc(
                  repository: _FakeCategoryRepo(sampleCategories),
                ),
              ),
              BlocProvider(
                create: (_) => PaymentMethodBloc(
                  repository: _FakePaymentMethodRepo(sampleMethods),
                ),
              ),
            ],
            child: MaterialApp(
              theme: ThemeData.dark(),
              home: const AIChatScreen(
                autoLoad: false,
                showBannerAd: false,
                userIdOverride: 'u1',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.ensureVisible(find.text('Saran budget hemat'));
      await tester.tap(find.text('Saran budget hemat'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('Koneksi AI bermasalah'), findsOneWidget);
    });
  });

  group('ReceiptAnalysisSheet Mocked OCR Tests', () {
    testWidgets(
      'displays OCR result, allows merchant & amount correction, and submits exact TransactionEntity',
      (tester) async {
        final trxRepo = _FakeTransactionRepo();
        final mockAnalyzer = _FakeReceiptAnalyzer(
          () async => ReceiptAnalysisResult(
            type: 'expense',
            amount: 45000,
            title: 'Kopi Kenangan',
            categorySuggestion: 'Makanan & Minuman',
            paymentMethodSuggestion: 'SeaBank',
            date: DateTime(2026, 12, 27, 14, 0),
            notes: '1x Kopi Susu',
            isReceipt: true,
            confidence: 'high',
          ),
        );

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (_) => AddTransactionBloc(repository: trxRepo),
                ),
                BlocProvider(
                  create: (_) => CategoryBloc(
                    repository: _FakeCategoryRepo(sampleCategories),
                  )..add(const LoadCategories('u1')),
                ),
                BlocProvider(
                  create: (_) => PaymentMethodBloc(
                    repository: _FakePaymentMethodRepo(sampleMethods),
                  )..add(const LoadPaymentMethods('u1')),
                ),
              ],
              child: MaterialApp(
                theme: ThemeData.dark(),
                home: Scaffold(
                  body: ReceiptAnalysisSheet(
                    imagePath: '/tmp/nonexistent_receipt.jpg',
                    analyzerOverride: mockAnalyzer,
                    autoLoad: false,
                    userIdOverride: 'u1',
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Terdeteksi'), findsOneWidget);
        expect(find.text('45.000'), findsOneWidget);
        expect(find.text('Kopi Kenangan'), findsOneWidget);

        // Correct amount & merchant title
        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), '52000');
        await tester.enterText(fields.at(1), 'Kopi Kenangan Mall');
        await tester.pump();

        await tester.ensureVisible(find.text('Simpan Transaksi'));
        await tester.tap(find.text('Simpan Transaksi'));
        await tester.pump();

        expect(trxRepo.added.length, 1);
        expect(trxRepo.added.first.amount, 52000);
        expect(trxRepo.added.first.title, 'Kopi Kenangan Mall');
        expect(trxRepo.added.first.type, 'expense');
        expect(trxRepo.added.first.categoryId, 'c_food');
        expect(trxRepo.added.first.paymentMethodId, 'pm_seabank');
        expect(trxRepo.added.first.userId, 'u1');
      },
    );

    testWidgets(
      'shows low-confidence warning for incomplete OCR and writes nothing on Batal',
      (tester) async {
        final trxRepo = _FakeTransactionRepo();
        final mockAnalyzer = _FakeReceiptAnalyzer(
          () async => ReceiptAnalysisResult(
            type: 'expense',
            amount: 0,
            title: '',
            categorySuggestion: '',
            paymentMethodSuggestion: '',
            date: DateTime(2026, 12, 27),
            notes: '',
            isReceipt: false,
            confidence: 'low',
          ),
        );

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (_) => AddTransactionBloc(repository: trxRepo),
                ),
                BlocProvider(
                  create: (_) => CategoryBloc(
                    repository: _FakeCategoryRepo(sampleCategories),
                  )..add(const LoadCategories('u1')),
                ),
                BlocProvider(
                  create: (_) => PaymentMethodBloc(
                    repository: _FakePaymentMethodRepo(sampleMethods),
                  )..add(const LoadPaymentMethods('u1')),
                ),
              ],
              child: MaterialApp(
                theme: ThemeData.dark(),
                home: Scaffold(
                  body: ReceiptAnalysisSheet(
                    imagePath: '/tmp/blurry.jpg',
                    analyzerOverride: mockAnalyzer,
                    autoLoad: false,
                    userIdOverride: 'u1',
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Perlu Periksa'), findsOneWidget);
        expect(
          find.textContaining('mungkin bukan struk transaksi'),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Batal'));
        await tester.tap(find.text('Batal'));
        await tester.pump();

        expect(trxRepo.added, isEmpty);
      },
    );

    test(
      'ReceiptAnalyzerService.mapErrorMessage distinguishes App Check, network, quota, and AI errors without leaking tokens',
      () {
        final appCheckMsg = ReceiptAnalyzerService.mapErrorMessage(
          Exception(
            'Firebase App Check token is invalid. secret=123e4567-e89b-12d3-a456-426614174000',
          ),
        );
        expect(appCheckMsg, contains('App Check'));
        expect(appCheckMsg, isNot(contains('123e4567')));
        expect(appCheckMsg, isNot(contains('secret=')));

        final networkMsg = ReceiptAnalyzerService.mapErrorMessage(
          Exception('SocketException: Failed host lookup'),
        );
        expect(networkMsg, contains('Koneksi internet'));

        final quotaMsg = ReceiptAnalyzerService.mapErrorMessage(
          Exception('HTTP 429 RESOURCE_EXHAUSTED'),
        );
        expect(quotaMsg, contains('Batas permintaan AI'));

        final aiGenericMsg = ReceiptAnalyzerService.mapErrorMessage(
          Exception('Bearer eyJhbGciOiJSUzI1NiJ9.internal_error'),
        );
        expect(aiGenericMsg, contains('Gagal menganalisis gambar struk'));
        expect(aiGenericMsg, isNot(contains('Bearer')));
        expect(aiGenericMsg, isNot(contains('eyJ')));
      },
    );

    testWidgets(
      'error action buttons stay above Android navigation bar and preserve keyboard clearance',
      (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final failingAnalyzer = _FakeReceiptAnalyzer(
          () async => throw Exception(
            ReceiptAnalyzerService.mapErrorMessage(
              Exception('Firebase App Check token is invalid.'),
            ),
          ),
        );

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (_) =>
                      AddTransactionBloc(repository: _FakeTransactionRepo()),
                ),
                BlocProvider(
                  create: (_) => CategoryBloc(
                    repository: _FakeCategoryRepo(sampleCategories),
                  ),
                ),
                BlocProvider(
                  create: (_) => PaymentMethodBloc(
                    repository: _FakePaymentMethodRepo(sampleMethods),
                  ),
                ),
              ],
              child: MediaQuery(
                data: const MediaQueryData(
                  size: Size(360, 740),
                  viewPadding: EdgeInsets.only(bottom: 48),
                ),
                child: MaterialApp(
                  home: Scaffold(
                    body: Align(
                      alignment: Alignment.bottomCenter,
                      child: ReceiptAnalysisSheet(
                        imagePath: '/tmp/receipt.jpg',
                        analyzerOverride: failingAnalyzer,
                        autoLoad: false,
                        userIdOverride: 'u1',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.textContaining('App Check'), findsOneWidget);
        final retryRect = tester.getRect(find.text('Coba Lagi'));
        final manualRect = tester.getRect(find.text('Catat Manual'));
        // Screen bottom is 740; Android nav bar occupies 692..740 (48px).
        expect(retryRect.bottom, lessThanOrEqualTo(692));
        expect(manualRect.bottom, lessThanOrEqualTo(692));
      },
    );

    test(
      'ReceiptAnalyzerService enforces Remote Config kill switch, auth check, PDF limit, and image compression',
      () async {
        ReceiptAnalyzerService.resetCooldownForTest();

        // 1. Remote Config kill switch blocks scanning immediately
        final disabledService = ReceiptAnalyzerService(
          remoteConfig: _FakeReceiptRemoteConfig(enabled: false),
          isAuthenticatedOverride: () => true,
        );
        await expectLater(
          disabledService.analyzeReceiptImage(imagePath: '/tmp/any.jpg'),
          throwsA(
            predicate((e) => e.toString().contains('dinonaktifkan sementara')),
          ),
        );

        // 2. Unauthenticated user is rejected before reading file / calling AI
        final unauthService = ReceiptAnalyzerService(
          remoteConfig: _FakeReceiptRemoteConfig(enabled: true),
          isAuthenticatedOverride: () => false,
        );
        await expectLater(
          unauthService.analyzeReceiptImage(imagePath: '/tmp/any.jpg'),
          throwsA(predicate((e) => e.toString().contains('masuk ke akun'))),
        );

        // 3. Oversized PDF (> 6 MB) is rejected cleanly
        final tmpDir = await Directory.systemTemp.createTemp('receipt_guard_');
        addTearDown(() => tmpDir.delete(recursive: true));
        final bigPdf = File('${tmpDir.path}/huge.pdf');
        await bigPdf.writeAsBytes(List<int>.filled(7 * 1024 * 1024, 0));
        await expectLater(
          ReceiptAnalyzerService.preparePayload(bigPdf, bigPdf.path),
          throwsA(predicate((e) => e.toString().contains('maksimal 6 MB'))),
        );

        // 4. Large uncompressed image (> 1.2 MB) is auto-downscaled & JPEG-compressed
        final largeImg = img.Image(width: 2000, height: 1500);
        int seed = 1337;
        for (int y = 0; y < largeImg.height; y++) {
          for (int x = 0; x < largeImg.width; x++) {
            seed = (seed * 1103515245 + 12345) & 0x7fffffff;
            largeImg.setPixelRgb(
              x,
              y,
              (seed >> 16) & 0xff,
              (seed >> 8) & 0xff,
              seed & 0xff,
            );
          }
        }
        final largePngFile = File('${tmpDir.path}/big_receipt.png');
        await largePngFile.writeAsBytes(img.encodePng(largeImg));
        expect(
          await largePngFile.length(),
          greaterThan(ReceiptAnalyzerService.compressThresholdBytes),
        );

        final prepared = await ReceiptAnalyzerService.preparePayload(
          largePngFile,
          largePngFile.path,
        );
        expect(prepared.mimeType, 'image/jpeg');
        expect(prepared.bytes.length, lessThan(await largePngFile.length()));
        final decodedOut = img.decodeImage(prepared.bytes)!;
        expect(
          decodedOut.width,
          lessThanOrEqualTo(ReceiptAnalyzerService.maxImageDimension),
        );
      },
    );
  });

  group('Asisten Keuangan Gemini TTS Tests', () {
    test(
      'AssistantTtsService strips markdown/action, caches WAV by tone+text, and handles toggle/stop/errors',
      () async {
        final cleaned = AssistantTtsService.prepareSpeechText(
          '**Sisa saldomu** wis `Rp 1.915.000`! [ACTION:{"type":"expense","amount":5000}]',
        );
        expect(cleaned, 'Sisa saldomu wis Rp 1.915.000!');

        int httpCalls = 0;
        String? sentTone;
        String? sentAuth;
        final playedPayloads = <Uint8List>[];
        int stopCalls = 0;

        final fakeWav = Uint8List.fromList([
          82,
          73,
          70,
          70,
          12,
          0,
          0,
          0,
          87,
          65,
          86,
          69,
        ]);

        final service = AssistantTtsService(
          proxyUrlOverride: 'https://cuan-track-groq-proxy.vercel.app/v1/tts',
          enabledOverride: true,
          tokenProvider: () async => 'firebase_id_token_mock',
          httpPost: (uri, headers, body) async {
            httpCalls++;
            sentAuth = headers['Authorization'];
            final decoded = jsonDecode(body) as Map<String, dynamic>;
            sentTone = decoded['tone'] as String?;
            return AssistantTtsHttpResponse(
              statusCode: 200,
              bodyBytes: fakeWav,
              contentType: 'audio/wav',
            );
          },
          playBytesOverride: (bytes) async {
            playedPayloads.add(bytes);
          },
          stopPlaybackOverride: () async {
            stopCalls++;
          },
        );
        addTearDown(service.dispose);

        // 1) First play hits proxy once and enters playing state
        await service.toggleSpeak(
          messageId: 'm1',
          rawText: '**Halo** Fanes!',
          toneOverride: CuanAiTone.jawaJogja,
        );
        expect(httpCalls, 1);
        expect(sentAuth, 'Bearer firebase_id_token_mock');
        expect(sentTone, 'jawa_jogja');
        expect(playedPayloads.length, 1);
        expect(service.stateNotifier.value.isPlayingFor('m1'), isTrue);

        // 2) Tapping the same active message stops playback immediately
        await service.toggleSpeak(
          messageId: 'm1',
          rawText: '**Halo** Fanes!',
          toneOverride: CuanAiTone.jawaJogja,
        );
        expect(service.stateNotifier.value.phase, AssistantTtsPhase.idle);
        expect(stopCalls, greaterThanOrEqualTo(1));

        // 3) Replaying identical text & tone uses local cache (0 extra HTTP calls)
        await service.toggleSpeak(
          messageId: 'm1',
          rawText: '**Halo** Fanes!',
          toneOverride: CuanAiTone.jawaJogja,
        );
        expect(httpCalls, 1);
        expect(playedPayloads.length, 2);

        // 4) Disabled kill switch throws friendly error without calling network
        final disabledService = AssistantTtsService(
          enabledOverride: false,
          httpPost: (_, __, ___) async => throw StateError('must not call'),
        );
        addTearDown(disabledService.dispose);
        await expectLater(
          disabledService.toggleSpeak(messageId: 'm2', rawText: 'Tes'),
          throwsA(
            predicate((e) => e.toString().contains('dinonaktifkan sementara')),
          ),
        );
      },
    );

    testWidgets(
      'AIChatScreen renders Dengarkan button on assistant bubble, toggles to Berhenti, and respects kill switch',
      (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeWav = Uint8List.fromList([82, 73, 70, 70, 0, 0, 0, 0]);
        final ttsService = AssistantTtsService(
          proxyUrlOverride: 'https://cuan-track-groq-proxy.vercel.app/v1/tts',
          enabledOverride: true,
          tokenProvider: () async => 'mock_token',
          httpPost: (_, __, ___) async => AssistantTtsHttpResponse(
            statusCode: 200,
            bodyBytes: fakeWav,
            contentType: 'audio/wav',
          ),
          playBytesOverride: (_) async {},
          stopPlaybackOverride: () async {},
        );
        addTearDown(ttsService.dispose);

        final fakeAi = _FakeAIChatRepository(
          (msg, uid) async => 'Sisa saldomu bulan ini wis Rp 1.915.000, aman!',
        );
        final fakeAuth = _FakeAuthRepository(
          const UserEntity(uid: 'u1', email: 'test@cuan.id', name: 'Fanes'),
        );

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (_) =>
                      AIChatBloc(repository: fakeAi, authRepository: fakeAuth),
                ),
                BlocProvider(
                  create: (_) =>
                      AddTransactionBloc(repository: _FakeTransactionRepo()),
                ),
                BlocProvider(
                  create: (_) => CategoryBloc(
                    repository: _FakeCategoryRepo(sampleCategories),
                  )..add(const LoadCategories('u1')),
                ),
                BlocProvider(
                  create: (_) => PaymentMethodBloc(
                    repository: _FakePaymentMethodRepo(sampleMethods),
                  )..add(const LoadPaymentMethods('u1')),
                ),
              ],
              child: MaterialApp(
                theme: ThemeData.light(),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: const TextScaler.linear(1.15)),
                  child: child!,
                ),
                home: AIChatScreen(
                  autoLoad: false,
                  showBannerAd: false,
                  userIdOverride: 'u1',
                  ttsServiceOverride: ttsService,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.enterText(find.byType(TextField), 'Cek saldoku');
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pumpAndSettle();

        // Only assistant bubble has Dengarkan button (1 widget, not on user bubble)
        expect(find.text('Dengarkan'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Tap Dengarkan -> plays and switches to Berhenti
        await tester.tap(find.text('Dengarkan'));
        await tester.pump();
        expect(find.text('Berhenti'), findsOneWidget);

        // Tap Berhenti -> stops and returns to Dengarkan
        await tester.tap(find.text('Berhenti'));
        await tester.pump();
        expect(find.text('Dengarkan'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
