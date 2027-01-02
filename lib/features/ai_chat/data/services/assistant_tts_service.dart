import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/services/ai_tone_service.dart';
import '../../../../core/services/remote_config_service.dart';

enum AssistantTtsPhase { idle, loading, playing }

class AssistantTtsState {
  final AssistantTtsPhase phase;
  final String? activeMessageId;

  const AssistantTtsState({required this.phase, this.activeMessageId});

  static const AssistantTtsState idle = AssistantTtsState(
    phase: AssistantTtsPhase.idle,
  );

  bool isLoadingFor(String messageId) =>
      phase == AssistantTtsPhase.loading && activeMessageId == messageId;

  bool isPlayingFor(String messageId) =>
      phase == AssistantTtsPhase.playing && activeMessageId == messageId;
}

class AssistantTtsHttpResponse {
  final int statusCode;
  final Uint8List bodyBytes;
  final String? contentType;

  const AssistantTtsHttpResponse({
    required this.statusCode,
    required this.bodyBytes,
    this.contentType,
  });
}

typedef AssistantTtsHttpPost =
    Future<AssistantTtsHttpResponse> Function(
      Uri url,
      Map<String, String> headers,
      String body,
    );

typedef AssistantTtsTokenProvider = Future<String?> Function();
typedef AssistantTtsPlayBytes = Future<void> Function(Uint8List wavBytes);
typedef AssistantTtsStopPlayback = Future<void> Function();

class AssistantTtsException implements Exception {
  final String message;
  const AssistantTtsException(this.message);

  @override
  String toString() => message;
}

/// On-demand Gemini TTS client for Asisten Keuangan replies.
///
/// Calls the trusted Vercel proxy (`/v1/tts`) authenticated with the user's
/// Firebase ID Token (never embedding any Gemini API key inside the APK),
/// caches synthesized WAV audio in memory by `(tone, text)` hash, and plays
/// through a dedicated [AudioPlayer] separate from short UI SFX.
class AssistantTtsService {
  static const int maxSpeechChars = 1000;
  static const int maxCacheEntries = 15;

  final RemoteConfigService? _remoteConfig;
  final String? _proxyUrlOverride;
  final bool? _enabledOverride;
  final AssistantTtsHttpPost _httpPost;
  final AssistantTtsTokenProvider _tokenProvider;
  final AssistantTtsPlayBytes? _playBytesOverride;
  final AssistantTtsStopPlayback? _stopPlaybackOverride;
  final Duration timeout;

  final ValueNotifier<AssistantTtsState> stateNotifier =
      ValueNotifier<AssistantTtsState>(AssistantTtsState.idle);

  final LinkedHashMap<String, Uint8List> _audioCache =
      LinkedHashMap<String, Uint8List>();

  AudioPlayer? _player;
  StreamSubscription<void>? _completeSub;
  int _requestSeq = 0;

  AssistantTtsService({
    RemoteConfigService? remoteConfig,
    String? proxyUrlOverride,
    bool? enabledOverride,
    AssistantTtsHttpPost? httpPost,
    AssistantTtsTokenProvider? tokenProvider,
    AssistantTtsPlayBytes? playBytesOverride,
    AssistantTtsStopPlayback? stopPlaybackOverride,
    this.timeout = const Duration(seconds: 35),
  }) : _remoteConfig = remoteConfig,
       _proxyUrlOverride = proxyUrlOverride,
       _enabledOverride = enabledOverride,
       _httpPost = httpPost ?? _defaultHttpPost,
       _tokenProvider = tokenProvider ?? _defaultTokenProvider,
       _playBytesOverride = playBytesOverride,
       _stopPlaybackOverride = stopPlaybackOverride;

  bool get isEnabled =>
      _enabledOverride ?? (_remoteConfig?.enableAiTts ?? true);

  String get _resolvedProxyUrl {
    final override = _proxyUrlOverride?.trim() ?? '';
    if (override.isNotEmpty) return override;
    return _remoteConfig?.ttsProxyUrl ?? RemoteConfigService.defaultTtsProxyUrl;
  }

  static Future<String?> _defaultTokenProvider() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return user.getIdToken();
  }

  static Future<AssistantTtsHttpResponse> _defaultHttpPost(
    Uri url,
    Map<String, String> headers,
    String body,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.postUrl(url);
      headers.forEach((k, v) => request.headers.set(k, v));
      request.add(utf8.encode(body));
      final response = await request.close();
      final chunks = await response.toList();
      final totalLen = chunks.fold<int>(0, (sum, c) => sum + c.length);
      final bytes = Uint8List(totalLen);
      var offset = 0;
      for (final chunk in chunks) {
        bytes.setRange(offset, offset + chunk.length, chunk);
        offset += chunk.length;
      }
      return AssistantTtsHttpResponse(
        statusCode: response.statusCode,
        bodyBytes: bytes,
        contentType: response.headers.contentType?.mimeType,
      );
    } finally {
      client.close(force: true);
    }
  }

  static bool _isAllowedProxyUri(Uri? uri) {
    if (uri == null || !uri.hasAuthority) return false;
    if (uri.scheme == 'https') return true;
    if (uri.scheme == 'http' &&
        (uri.host == 'localhost' ||
            uri.host == '127.0.0.1' ||
            uri.host == '10.0.2.2')) {
      return true;
    }
    return false;
  }

  /// Strips action JSON tags and Markdown formatting so TTS reads clean natural
  /// sentences without reading punctuation syntax aloud.
  static String prepareSpeechText(
    String rawText, {
    int maxChars = maxSpeechChars,
  }) {
    var text = rawText;
    final actionIdx = text.indexOf('[ACTION:');
    if (actionIdx != -1) {
      text = text.substring(0, actionIdx);
    }
    text = text
        .replaceAll(RegExp(r'```[\s\S]*?```'), ' ')
        .replaceAllMapped(RegExp(r'`([^`]+)`'), (m) => m.group(1) ?? '')
        .replaceAllMapped(
          RegExp(r'\[([^\]]+)\]\([^)]+\)'),
          (m) => m.group(1) ?? '',
        )
        .replaceAll(RegExp(r'[*_~#>]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (text.length > maxChars) {
      final cut = text.substring(0, maxChars);
      final lastPeriod = cut.lastIndexOf(RegExp(r'[.!?]'));
      text =
          (lastPeriod > maxChars ~/ 2 ? cut.substring(0, lastPeriod + 1) : cut)
              .trim();
    }
    return text;
  }

  static String buildCacheKey(String cleanText, CuanAiTone tone) {
    final digest = sha256.convert(utf8.encode('${tone.storageKey}|$cleanText'));
    return digest.toString();
  }

  /// Toggles playback for [messageId]:
  /// - If already loading or playing [messageId], stops immediately.
  /// - Otherwise stops any previous audio, uses cached WAV if present, or
  ///   synthesizes via `/v1/tts` and plays immediately.
  Future<void> toggleSpeak({
    required String messageId,
    required String rawText,
    CuanAiTone? toneOverride,
  }) async {
    final current = stateNotifier.value;
    if (current.activeMessageId == messageId &&
        current.phase != AssistantTtsPhase.idle) {
      await stop();
      return;
    }

    if (!isEnabled) {
      throw const AssistantTtsException(
        'Fitur suara Asisten sedang dinonaktifkan sementara.',
      );
    }

    final cleanText = prepareSpeechText(rawText);
    if (cleanText.isEmpty) {
      throw const AssistantTtsException(
        'Tidak ada teks yang bisa dibacakan pada pesan ini.',
      );
    }

    await stop();
    final seq = ++_requestSeq;
    final tone = toneOverride ?? AIToneService.instance.currentTone;
    final cacheKey = buildCacheKey(cleanText, tone);

    stateNotifier.value = AssistantTtsState(
      phase: AssistantTtsPhase.loading,
      activeMessageId: messageId,
    );

    try {
      Uint8List? wavBytes = _audioCache.remove(cacheKey);
      if (wavBytes != null) {
        // Refresh LRU order.
        _audioCache[cacheKey] = wavBytes;
      } else {
        wavBytes = await _fetchSynthesizedAudio(
          cleanText: cleanText,
          tone: tone,
        );
        if (_requestSeq != seq) return;
        _rememberInCache(cacheKey, wavBytes);
      }

      if (_requestSeq != seq) return;

      stateNotifier.value = AssistantTtsState(
        phase: AssistantTtsPhase.playing,
        activeMessageId: messageId,
      );

      await _playAudioBytes(wavBytes, seq);
    } catch (e) {
      if (_requestSeq == seq) {
        stateNotifier.value = AssistantTtsState.idle;
      }
      if (e is AssistantTtsException) rethrow;
      throw const AssistantTtsException(
        'Gagal memutar suara Asisten saat ini. Coba lagi ya.',
      );
    }
  }

  void _rememberInCache(String key, Uint8List bytes) {
    _audioCache[key] = bytes;
    while (_audioCache.length > maxCacheEntries) {
      _audioCache.remove(_audioCache.keys.first);
    }
  }

  @visibleForTesting
  int get cacheLength => _audioCache.length;

  @visibleForTesting
  void clearCache() => _audioCache.clear();

  Future<Uint8List> _fetchSynthesizedAudio({
    required String cleanText,
    required CuanAiTone tone,
  }) async {
    final uri = Uri.tryParse(_resolvedProxyUrl);
    if (!_isAllowedProxyUri(uri)) {
      throw const AssistantTtsException(
        'URL layanan suara Asisten belum dikonfigurasi dengan benar.',
      );
    }

    final idToken = await _tokenProvider();
    if (idToken == null || idToken.trim().isEmpty) {
      throw const AssistantTtsException(
        'Silakan masuk kembali ke akun untuk menggunakan fitur suara.',
      );
    }

    final payload = jsonEncode({'text': cleanText, 'tone': tone.storageKey});

    AssistantTtsHttpResponse response;
    try {
      response = await _httpPost(uri!, {
        'Content-Type': 'application/json; charset=utf-8',
        'Accept': 'audio/wav, application/json',
        'Authorization': 'Bearer ${idToken.trim()}',
      }, payload).timeout(timeout);
    } on TimeoutException {
      throw const AssistantTtsException(
        'Permintaan suara melewati batas waktu. Coba lagi sebentar lagi.',
      );
    } on SocketException {
      throw const AssistantTtsException(
        'Koneksi internet bermasalah. Pastikan jaringan lancar lalu coba lagi.',
      );
    } on HandshakeException {
      throw const AssistantTtsException(
        'Koneksi aman ke server suara gagal. Coba lagi beberapa saat lagi.',
      );
    } on HttpException {
      throw const AssistantTtsException(
        'Gangguan koneksi ke server suara. Coba lagi ya.',
      );
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const AssistantTtsException(
        'Sesi akun ditolak oleh server. Silakan login ulang.',
      );
    }
    if (response.statusCode == 429) {
      throw const AssistantTtsException(
        'Terlalu banyak permintaan suara dalam 1 menit. Tunggu sebentar ya.',
      );
    }
    if (response.statusCode == 503) {
      throw const AssistantTtsException(
        'Fitur suara Asisten belum diaktifkan di server.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const AssistantTtsException(
        'Layanan suara sedang mengalami gangguan sementara.',
      );
    }
    if (response.bodyBytes.isEmpty) {
      throw const AssistantTtsException(
        'Server tidak mengembalikan data suara.',
      );
    }
    return response.bodyBytes;
  }

  Future<void> _playAudioBytes(Uint8List wavBytes, int seq) async {
    if (_playBytesOverride != null) {
      await _playBytesOverride(wavBytes);
      return;
    }

    final player = _ensurePlayer();
    try {
      final tempDir = await getTemporaryDirectory();
      final wavFile = File('${tempDir.path}/cuan_assistant_tts.wav');
      await wavFile.writeAsBytes(wavBytes, flush: true);
      if (_requestSeq != seq) return;
      await player.stop();
      await player.play(DeviceFileSource(wavFile.path), volume: 1.0);
    } catch (_) {
      if (_requestSeq != seq) return;
      await player.stop();
      await player.play(BytesSource(wavBytes, mimeType: 'audio/wav'));
    }
  }

  AudioPlayer _ensurePlayer() {
    if (_player != null) return _player!;
    final player = AudioPlayer(playerId: 'cuan_assistant_tts');
    player.setReleaseMode(ReleaseMode.stop);
    _completeSub = player.onPlayerComplete.listen((_) {
      if (stateNotifier.value.phase == AssistantTtsPhase.playing) {
        stateNotifier.value = AssistantTtsState.idle;
      }
    });
    _player = player;
    return player;
  }

  Future<void> stop() async {
    _requestSeq++;
    stateNotifier.value = AssistantTtsState.idle;
    try {
      if (_stopPlaybackOverride != null) {
        await _stopPlaybackOverride();
      } else {
        await _player?.stop();
      }
    } catch (_) {
      // Never propagate audio stop errors during UI transitions/dispose.
    }
  }

  Future<void> dispose() async {
    await stop();
    await _completeSub?.cancel();
    _completeSub = null;
    try {
      await _player?.dispose();
    } catch (_) {}
    _player = null;
    stateNotifier.dispose();
  }
}
