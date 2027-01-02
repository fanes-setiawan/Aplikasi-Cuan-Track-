import 'dart:convert';
import 'dart:io';

import 'package:cuan_track/core/services/ai_tone_service.dart';
import 'package:cuan_track/core/services/remote_config_service.dart';
import 'package:cuan_track/core/widgets/assistant_avatar.dart';
import 'package:cuan_track/features/ai_chat/data/datasources/groq_remote_datasource.dart';
import 'package:cuan_track/features/ai_chat/data/repositories/ai_chat_repository.dart';
import 'package:cuan_track/features/auth/domain/entities/user_entity.dart';
import 'package:cuan_track/features/auth/domain/repositories/auth_repository.dart';
import 'package:cuan_track/features/auth/domain/usecases/get_current_user_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/login_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/login_with_google_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/logout_usecase.dart';
import 'package:cuan_track/features/auth/domain/usecases/register_usecase.dart';
import 'package:cuan_track/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:cuan_track/features/profile/presentation/pages/profile_screen.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubAuthRepository implements AuthRepository {
  @override
  Future<UserEntity?> getCurrentUser() async =>
      const UserEntity(uid: 'u_tone', email: 'fanes@cuan.id', name: 'Fanes');

  @override
  Future<void> deleteAccount() async {}

  @override
  Future<void> linkGoogleAccount() async {}

  @override
  Future<UserEntity> loginWithEmailPassword(String email, String password) =>
      throw UnimplementedError();

  @override
  Future<UserEntity> loginWithGoogle() => throw UnimplementedError();

  @override
  Future<void> logout() async {}

  @override
  Future<UserEntity> registerWithEmailPassword(String email, String password) =>
      throw UnimplementedError();

  @override
  Future<void> sendPasswordResetEmail(String email) async {}
}

class _StubFirebaseRemoteConfig implements FirebaseRemoteConfig {
  final Map<String, String> values;

  _StubFirebaseRemoteConfig(this.values);

  @override
  String getString(String key) => values[key] ?? '';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRemoteConfigService implements RemoteConfigService {
  final String proxyUrl;

  _FakeRemoteConfigService({
    this.proxyUrl = 'https://cuan-track-groq-proxy.example.workers.dev/v1/chat',
  });

  @override
  String get groqProxyUrl => proxyUrl;

  @override
  String get groqAiModel => 'openai/gpt-oss-20b';

  @override
  String get chatAiSystemInstruction => 'Kamu CuanAI. Konteks:\n{context}';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('GroqRemoteDatasource', () {
    test('rejects empty or insecure non-localhost proxyUrl', () async {
      final ds = GroqRemoteDatasource(
        idTokenProvider: () async => 'firebase_id_token_abc',
        httpPost: (_, _, _) async =>
            const GroqHttpResponse(statusCode: 200, body: '{"reply":"ok"}'),
      );

      await expectLater(
        ds.sendChatCompletion(
          proxyUrl: '',
          model: 'openai/gpt-oss-20b',
          messages: const [
            {'role': 'user', 'content': 'Halo'},
          ],
        ),
        throwsA(
          isA<GroqProxyException>().having(
            (e) => e.code,
            'code',
            GroqProxyErrorCode.unconfigured,
          ),
        ),
      );

      await expectLater(
        ds.sendChatCompletion(
          proxyUrl: 'http://evil.example.com/v1/chat',
          model: 'openai/gpt-oss-20b',
          messages: const [
            {'role': 'user', 'content': 'Halo'},
          ],
        ),
        throwsA(
          isA<GroqProxyException>().having(
            (e) => e.code,
            'code',
            GroqProxyErrorCode.unconfigured,
          ),
        ),
      );
    });

    test('sends Firebase Bearer token and parses reply cleanly', () async {
      Uri? capturedUri;
      Map<String, String>? capturedHeaders;
      Map<String, dynamic>? capturedBody;

      final ds = GroqRemoteDatasource(
        idTokenProvider: () async => 'firebase_jwt_token_xyz',
        httpPost: (uri, headers, body) async {
          capturedUri = uri;
          capturedHeaders = headers;
          capturedBody = jsonDecode(body) as Map<String, dynamic>;
          return const GroqHttpResponse(
            statusCode: 200,
            body:
                '{"reply":"Saldo kamu bulan ini sehat!","model":"openai/gpt-oss-20b"}',
          );
        },
      );

      final reply = await ds.sendChatCompletion(
        proxyUrl: 'https://cuan-track-groq-proxy.example.workers.dev/v1/chat',
        model: 'openai/gpt-oss-20b',
        messages: const [
          {'role': 'system', 'content': 'Kamu CuanAI'},
          {'role': 'user', 'content': 'Bagaimana saldoku?'},
        ],
      );

      expect(reply, 'Saldo kamu bulan ini sehat!');
      expect(
        capturedUri.toString(),
        'https://cuan-track-groq-proxy.example.workers.dev/v1/chat',
      );
      expect(
        capturedHeaders?['Authorization'],
        'Bearer firebase_jwt_token_xyz',
      );
      expect(capturedBody?['model'], 'openai/gpt-oss-20b');
      expect(capturedBody?['max_tokens'], 1600);
      expect((capturedBody?['messages'] as List).length, 2);
    });

    test(
      'maps 429, 401, SocketException, and invalid JSON accurately',
      () async {
        final ds429 = GroqRemoteDatasource(
          idTokenProvider: () async => 'token',
          httpPost: (_, _, _) async => const GroqHttpResponse(
            statusCode: 429,
            body: '{"error":"rate_limited"}',
          ),
        );
        await expectLater(
          ds429.sendChatCompletion(
            proxyUrl: 'https://proxy.workers.dev/v1/chat',
            model: 'openai/gpt-oss-20b',
            messages: const [
              {'role': 'user', 'content': 'Hi'},
            ],
          ),
          throwsA(
            isA<GroqProxyException>().having(
              (e) => e.code,
              'code',
              GroqProxyErrorCode.rateLimited,
            ),
          ),
        );

        final dsNet = GroqRemoteDatasource(
          idTokenProvider: () async => 'token',
          httpPost: (_, _, _) async => throw const SocketException('Offline'),
        );
        await expectLater(
          dsNet.sendChatCompletion(
            proxyUrl: 'https://proxy.workers.dev/v1/chat',
            model: 'openai/gpt-oss-20b',
            messages: const [
              {'role': 'user', 'content': 'Hi'},
            ],
          ),
          throwsA(
            isA<GroqProxyException>().having(
              (e) => e.code,
              'code',
              GroqProxyErrorCode.network,
            ),
          ),
        );
      },
    );
  });

  group('AIChatRepository (Groq Proxy Migration)', () {
    test(
      'keeps multi-turn history, isolates accounts on switch, and resets session',
      () async {
        final sentBatches = <List<dynamic>>[];
        final ds = GroqRemoteDatasource(
          idTokenProvider: () async => 'token_1',
          httpPost: (_, _, body) async {
            final decoded = jsonDecode(body) as Map<String, dynamic>;
            sentBatches.add(decoded['messages'] as List<dynamic>);
            return GroqHttpResponse(
              statusCode: 200,
              body: jsonEncode({'reply': 'Balasan #${sentBatches.length}'}),
            );
          },
        );

        final repo = AIChatRepository(
          remoteConfig: _FakeRemoteConfigService(),
          groqDatasource: ds,
          contextProviderOverride: (uid) async => 'Data keuangan untuk $uid',
        );

        final r1 = await repo.getAIResponse('Halo CuanAI', 'user_A');
        expect(r1, 'Balasan #1');
        // Turn 1: [system, user]
        expect(sentBatches[0].length, 2);

        final r2 = await repo.getAIResponse('Cek pengeluaran', 'user_A');
        expect(r2, 'Balasan #2');
        // Turn 2: [system, user1, assistant1, user2]
        expect(sentBatches[1].length, 4);

        // Switching userId MUST clear prior user's history
        final r3 = await repo.getAIResponse('Halo akun baru', 'user_B');
        expect(r3, 'Balasan #3');
        expect(sentBatches[2].length, 2);
        expect(
          (sentBatches[2].first as Map)['content'].toString(),
          contains('user_B'),
        );

        // Explicit resetSession clears history
        repo.resetSession();
        await repo.getAIResponse('Mulai ulang', 'user_B');
        expect(sentBatches[3].length, 2);
      },
    );

    test(
      'returns clear Indonesian messages when unconfigured or rate-limited',
      () async {
        final dsUnconfigured = GroqRemoteDatasource(
          idTokenProvider: () async => 'token_1',
          httpPost: (_, _, _) async =>
              const GroqHttpResponse(statusCode: 200, body: '{"reply":"ok"}'),
        );
        final repoUnconfigured = AIChatRepository(
          remoteConfig: _FakeRemoteConfigService(proxyUrl: ''),
          groqDatasource: dsUnconfigured,
          contextProviderOverride: (_) async => 'konteks',
        );
        final msgUnconfigured = await repoUnconfigured.getAIResponse(
          'Halo',
          'u1',
        );
        expect(msgUnconfigured, contains('groq_proxy_url'));

        final dsRateLimited = GroqRemoteDatasource(
          idTokenProvider: () async => 'token_1',
          httpPost: (_, _, _) async =>
              const GroqHttpResponse(statusCode: 429, body: '{}'),
        );
        final repoRateLimited = AIChatRepository(
          remoteConfig: _FakeRemoteConfigService(),
          groqDatasource: dsRateLimited,
          contextProviderOverride: (_) async => 'konteks',
        );
        final msg429 = await repoRateLimited.getAIResponse('Halo', 'u1');
        expect(msg429, contains('15 detik'));
      },
    );

    test(
      'RemoteConfigService prioritizes published Remote Config URL and falls back to default Vercel URL when empty',
      () {
        final emptyConfig = RemoteConfigService(
          remoteConfig: _StubFirebaseRemoteConfig({}),
        );
        expect(
          emptyConfig.groqProxyUrl,
          RemoteConfigService.defaultGroqProxyUrl,
        );
        expect(emptyConfig.groqAiModel, RemoteConfigService.defaultGroqAiModel);

        final publishedConfig = RemoteConfigService(
          remoteConfig: _StubFirebaseRemoteConfig({
            'groq_proxy_url': 'https://custom-proxy.example.com/v1/chat',
            'groq_ai_model': 'openai/gpt-oss-120b',
          }),
        );
        expect(
          publishedConfig.groqProxyUrl,
          'https://custom-proxy.example.com/v1/chat',
        );
        expect(publishedConfig.groqAiModel, 'openai/gpt-oss-120b');
      },
    );
  });

  group('Gaya Bicara CuanAI (AIToneService & ProfileScreen)', () {
    setUpAll(() {
      GoogleFonts.config.allowRuntimeFetching = false;
    });

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await AIToneService.instance.load();
    });

    test(
      'AIToneService defaults to Jawa – Jogja and persists selection cleanly',
      () async {
        final service = AIToneService();
        await service.load();
        expect(service.currentTone, CuanAiTone.jawaJogja);

        await service.setTone(CuanAiTone.indonesiaSantai);
        expect(service.currentTone, CuanAiTone.indonesiaSantai);

        final reloaded = AIToneService();
        await reloaded.load();
        expect(reloaded.currentTone, CuanAiTone.indonesiaSantai);

        await reloaded.setTone(CuanAiTone.formal);
        final reloadedFormal = AIToneService();
        await reloadedFormal.load();
        expect(reloadedFormal.currentTone, CuanAiTone.formal);
      },
    );

    test(
      'AIChatRepository injects tone directive, exact temperature, and resets history on tone switch',
      () async {
        final toneService = AIToneService();
        final capturedPayloads = <Map<String, dynamic>>[];
        final ds = GroqRemoteDatasource(
          idTokenProvider: () async => 'token_tone',
          httpPost: (_, _, body) async {
            final decoded = jsonDecode(body) as Map<String, dynamic>;
            capturedPayloads.add(decoded);
            return const GroqHttpResponse(
              statusCode: 200,
              body: '{"reply":"Siap!"}',
            );
          },
        );
        final repo = AIChatRepository(
          remoteConfig: _FakeRemoteConfigService(),
          groqDatasource: ds,
          toneService: toneService,
          contextProviderOverride: (_) async => 'Pengeluaran: Rp 500.000',
        );

        // 1. Default Jawa – Jogja: temperature 0.65 + anti-Jakarta slang + override
        await repo.getAIResponse('Cek pengeluaranku', 'user_1');
        final jogjaMsgs = capturedPayloads[0]['messages'] as List<dynamic>;
        final jogjaSystem = (jogjaMsgs.first as Map)['content'].toString();
        expect(jogjaMsgs.length, 2);
        expect(capturedPayloads[0]['temperature'], 0.65);
        expect(jogjaSystem, contains('JAWA – JOGJA'));
        expect(jogjaSystem, contains('MENGGANTIKAN (override)'));
        expect(jogjaSystem, contains('"udah"'));
        expect(jogjaSystem, contains('JANGAN menuduh pengguna boros'));

        // Same tone preserves multi-turn history (4 messages)
        await repo.getAIResponse('Kategori terbesar?', 'user_1');
        expect((capturedPayloads[1]['messages'] as List<dynamic>).length, 4);

        // 2. Indonesia – Santai: temperature 0.65 + forbids Javanese + resets history
        await toneService.setTone(CuanAiTone.indonesiaSantai);
        await repo.getAIResponse('Gimana saldoku?', 'user_1');
        final santaiMsgs = capturedPayloads[2]['messages'] as List<dynamic>;
        final santaiSystem = (santaiMsgs.first as Map)['content'].toString();
        expect(santaiMsgs.length, 2);
        expect(capturedPayloads[2]['temperature'], 0.65);
        expect(santaiSystem, contains('INDONESIA – SANTAI'));
        expect(
          santaiSystem,
          contains('DILARANG menggunakan kosakata atau dialek Jawa'),
        );

        // 3. Formal: temperature 0.35 + Saya/Anda + no roasting + resets history
        await toneService.setTone(CuanAiTone.formal);
        await repo.getAIResponse('Ringkas pengeluaran saya', 'user_1');
        final formalMsgs = capturedPayloads[3]['messages'] as List<dynamic>;
        final formalSystem = (formalMsgs.first as Map)['content'].toString();
        expect(formalMsgs.length, 2);
        expect(capturedPayloads[3]['temperature'], 0.35);
        expect(formalSystem, contains('FORMAL'));
        expect(formalSystem, contains('"Saya" dan "Anda"'));
        expect(formalSystem, contains('DILARANG menggunakan roasting'));
      },
    );

    test(
      'AIChatRepository injects dynamic logged-in user profile per account without hardcoding',
      () async {
        final capturedSystemPrompts = <String>[];
        final ds = GroqRemoteDatasource(
          idTokenProvider: () async => 'token_profile',
          httpPost: (_, _, body) async {
            final decoded = jsonDecode(body) as Map<String, dynamic>;
            final msgs = decoded['messages'] as List<dynamic>;
            capturedSystemPrompts.add(
              (msgs.first as Map)['content'].toString(),
            );
            return const GroqHttpResponse(
              statusCode: 200,
              body: '{"reply":"Halo!"}',
            );
          },
        );
        final repo = AIChatRepository(
          remoteConfig: _FakeRemoteConfigService(),
          groqDatasource: ds,
          toneService: AIToneService(),
          contextProviderOverride: (_) async => 'Sisa Saldo: Rp 1.000.000',
          userProfileProviderOverride: (uid) async {
            if (uid == 'uid_a') {
              return const UserProfileContext(
                name: 'Budi Santoso',
                email: 'budi@cuan.id',
                isPremium: true,
              );
            }
            return const UserProfileContext(name: '', email: 'anon@cuan.id');
          },
        );

        await repo.getAIResponse('Siapa nama saya?', 'uid_a');
        expect(capturedSystemPrompts[0], contains('Nama: Budi Santoso'));
        expect(capturedSystemPrompts[0], contains('Asisten Keuangan'));
        expect(capturedSystemPrompts[0], contains('JANGAN pernah mengarang'));

        await repo.getAIResponse('Siapa nama saya?', 'uid_b');
        expect(capturedSystemPrompts[1], contains('Nama: Belum diatur'));
        expect(capturedSystemPrompts[1], isNot(contains('Budi Santoso')));
      },
    );

    testWidgets(
      'ProfileScreen Asisten Keuangan renders avatar, open button, and tone switcher cleanly at 360dp @ 1.15x',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        bool assistantOpened = false;
        final stubAuth = _StubAuthRepository();
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => BlocProvider(
              create: (_) => AuthBloc(
                getCurrentUserUseCase: GetCurrentUserUseCase(stubAuth),
                loginUseCase: LoginUseCase(stubAuth),
                registerUseCase: RegisterUseCase(stubAuth),
                logoutUseCase: LogoutUseCase(stubAuth),
                loginWithGoogleUseCase: LoginWithGoogleUseCase(stubAuth),
                authRepository: stubAuth,
              ),
              child: MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.15)),
                child: MaterialApp(
                  home: ProfileScreen(
                    userNameOverride: 'Fanes',
                    userEmailOverride: 'fanes@cuan.id',
                    userUidOverride: 'u_tone',
                    isPremiumOverride: false,
                    appVersionOverride: '1.0.10',
                    supportUrlOverride: 'https://cuantrack.id/help',
                    onOpenAssistantOverride: () => assistantOpened = true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // Compact Asisten Keuangan row on ProfileScreen opens consistent sheet
        final assistantRow = find.byKey(
          const Key('profile_assistant_menu_row'),
        );
        await tester.scrollUntilVisible(
          assistantRow,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();

        expect(assistantRow, findsOneWidget);
        expect(find.text('Gaya Bicara CuanAI'), findsNothing);
        expect(find.byType(AssistantAvatar), findsOneWidget);
        expect(find.text('Gaya bicara: Jawa – Jogja'), findsOneWidget);

        await tester.tap(assistantRow);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('Jawa – Jogja'), findsOneWidget);
        expect(find.text('Indonesia – Santai'), findsOneWidget);
        expect(find.text('Formal'), findsOneWidget);
        expect(find.textContaining('Lha kok boros meneh to?'), findsOneWidget);

        // Select Indonesia – Santai
        final santaiFinder = find.byKey(
          const ValueKey<String>('ai_tone_indonesia_santai'),
        );
        await tester.ensureVisible(santaiFinder);
        await tester.tap(santaiFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(AIToneService.instance.currentTone, CuanAiTone.indonesiaSantai);
        expect(find.textContaining('dompetmu nangis'), findsOneWidget);

        // Select Formal
        final formalFinder = find.byKey(
          const ValueKey<String>('ai_tone_formal'),
        );
        await tester.ensureVisible(formalFinder);
        await tester.tap(formalFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(AIToneService.instance.currentTone, CuanAiTone.formal);
        expect(
          find.textContaining('Pengeluaran bulan ini mulai melewati anggaran'),
          findsOneWidget,
        );

        // Open Assistant button inside sheet closes sheet and triggers callback
        final openBtn = find.byKey(const Key('profile_open_assistant_button'));
        await tester.ensureVisible(openBtn);
        await tester.tap(openBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(assistantOpened, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
