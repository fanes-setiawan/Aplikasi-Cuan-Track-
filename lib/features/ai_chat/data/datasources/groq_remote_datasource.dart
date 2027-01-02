import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';

enum GroqProxyErrorCode {
  unconfigured,
  unauthenticated,
  rateLimited,
  network,
  server,
  invalidResponse,
}

class GroqProxyException implements Exception {
  final GroqProxyErrorCode code;
  final String message;
  final int? statusCode;

  const GroqProxyException(this.code, this.message, {this.statusCode});

  @override
  String toString() =>
      'GroqProxyException($code, status=$statusCode): $message';
}

class GroqHttpResponse {
  final int statusCode;
  final String body;

  const GroqHttpResponse({required this.statusCode, required this.body});
}

typedef GroqHttpPost =
    Future<GroqHttpResponse> Function(
      Uri url,
      Map<String, String> headers,
      String body,
    );

typedef FirebaseIdTokenProvider = Future<String?> Function();

/// Calls the trusted Cloudflare Worker Groq proxy using the signed-in user's
/// Firebase ID Token. The Groq API key never lives inside the Flutter app.
class GroqRemoteDatasource {
  final GroqHttpPost _httpPost;
  final FirebaseIdTokenProvider _idTokenProvider;
  final Duration timeout;

  GroqRemoteDatasource({
    GroqHttpPost? httpPost,
    FirebaseIdTokenProvider? idTokenProvider,
    this.timeout = const Duration(seconds: 30),
  }) : _httpPost = httpPost ?? _defaultHttpPost,
       _idTokenProvider = idTokenProvider ?? _defaultIdTokenProvider;

  static Future<String?> _defaultIdTokenProvider() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return user.getIdToken();
  }

  static Future<GroqHttpResponse> _defaultHttpPost(
    Uri url,
    Map<String, String> headers,
    String body,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.postUrl(url);
      headers.forEach((key, value) {
        request.headers.set(key, value);
      });
      request.add(utf8.encode(body));
      final response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();
      return GroqHttpResponse(
        statusCode: response.statusCode,
        body: responseBody,
      );
    } finally {
      client.close(force: true);
    }
  }

  static bool _isAllowedProxyUri(Uri? uri) {
    if (uri == null || !uri.hasAuthority) return false;
    if (uri.scheme == 'https') return true;
    // Allow plain HTTP only for local wrangler dev / Android emulator loopback.
    if (uri.scheme == 'http' &&
        (uri.host == 'localhost' ||
            uri.host == '127.0.0.1' ||
            uri.host == '10.0.2.2')) {
      return true;
    }
    return false;
  }

  Future<String> sendChatCompletion({
    required String proxyUrl,
    required String model,
    required List<Map<String, String>> messages,
    double temperature = 0.5,
    int maxTokens = 1600,
  }) async {
    final trimmedUrl = proxyUrl.trim();
    final uri = Uri.tryParse(trimmedUrl);
    if (trimmedUrl.isEmpty || !_isAllowedProxyUri(uri)) {
      throw const GroqProxyException(
        GroqProxyErrorCode.unconfigured,
        'URL proxy Groq belum dikonfigurasi atau tidak valid.',
      );
    }

    final idToken = await _idTokenProvider();
    if (idToken == null || idToken.trim().isEmpty) {
      throw const GroqProxyException(
        GroqProxyErrorCode.unauthenticated,
        'Token autentikasi Firebase tidak tersedia.',
        statusCode: 401,
      );
    }

    final payload = jsonEncode({
      'model': model,
      'messages': messages,
      'temperature': temperature,
      'max_tokens': maxTokens,
    });

    GroqHttpResponse response;
    try {
      response = await _httpPost(uri!, {
        'Content-Type': 'application/json; charset=utf-8',
        'Accept': 'application/json',
        'Authorization': 'Bearer ${idToken.trim()}',
      }, payload).timeout(timeout);
    } on TimeoutException {
      throw const GroqProxyException(
        GroqProxyErrorCode.network,
        'Permintaan ke server AI melewati batas waktu.',
      );
    } on SocketException {
      throw const GroqProxyException(
        GroqProxyErrorCode.network,
        'Tidak dapat terhubung ke jaringan internet.',
      );
    } on HandshakeException {
      throw const GroqProxyException(
        GroqProxyErrorCode.network,
        'Koneksi aman (TLS) ke server AI gagal.',
      );
    } on HttpException {
      throw const GroqProxyException(
        GroqProxyErrorCode.network,
        'Terjadi gangguan koneksi HTTP ke server AI.',
      );
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw GroqProxyException(
        GroqProxyErrorCode.unauthenticated,
        'Autentikasi ke server AI ditolak.',
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode == 429) {
      throw GroqProxyException(
        GroqProxyErrorCode.rateLimited,
        'Batas permintaan AI tercapai sementara.',
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GroqProxyException(
        GroqProxyErrorCode.server,
        'Server AI mengembalikan error (${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final reply = decoded['reply'];
        if (reply is String && reply.trim().isNotEmpty) {
          return reply.trim();
        }
      }
    } catch (_) {
      // Handled below as invalidResponse.
    }

    throw GroqProxyException(
      GroqProxyErrorCode.invalidResponse,
      'Format balasan dari server AI tidak valid.',
      statusCode: response.statusCode,
    );
  }
}
