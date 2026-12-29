import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../features/smart_capture/domain/services/temp_file_cleaner.dart';

enum ShareIngestionStatus { accepted, duplicate, invalidFile }

class SharedDocumentItem {
  final String path;
  final String mimeType;
  final String sha256Hash;
  final DateTime receivedAt;

  const SharedDocumentItem({
    required this.path,
    required this.mimeType,
    required this.sha256Hash,
    required this.receivedAt,
  });

  bool get isPdf => mimeType == 'application/pdf';
}

/// Receives receipt images and PDF transfer proofs shared to Cuan Track from
/// external apps (e.g., SeaBank, BCA, Mandiri, BRI, GoPay, DANA, OVO, WhatsApp)
/// via native Android `ACTION_SEND` / `ACTION_SEND_MULTIPLE`.
///
/// Features:
/// - Validates supported formats (JPEG, PNG, WEBP, PDF) and file existence
/// - SHA-256 content deduplication to prevent processing the same file twice
/// - Buffers pending items received before login or during PIN lock
/// - Automatically cleans up duplicate/rejected managed temporary files
class ShareReceiptService {
  ShareReceiptService({
    MethodChannel? channel,
    Duration deduplicationWindow = const Duration(minutes: 10),
  }) : _channel = channel ?? _defaultChannel,
       _deduplicationWindow = deduplicationWindow {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  static const MethodChannel _defaultChannel = MethodChannel(
    'com.fanes.cuan_track/share_intent',
  );

  static final ShareReceiptService instance = ShareReceiptService();

  static const Set<String> supportedExtensions = <String>{
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.pdf',
  };

  final MethodChannel _channel;
  final Duration _deduplicationWindow;

  final StreamController<SharedDocumentItem> _sharedItemController =
      StreamController<SharedDocumentItem>.broadcast();

  final List<SharedDocumentItem> _pendingQueue = <SharedDocumentItem>[];
  final Map<String, DateTime> _recentHashes = <String, DateTime>{};
  bool _bootstrapped = false;

  /// Stream of validated, deduplicated shared documents.
  Stream<SharedDocumentItem> get onSharedDocument =>
      _sharedItemController.stream;

  /// Backward-compatible path stream.
  Stream<String> get onSharedImagePath =>
      _sharedItemController.stream.map((item) => item.path);

  /// Whether there are buffered shared documents waiting to be presented
  /// (e.g., received before login or while app was PIN-locked).
  bool get hasPendingDocuments => _pendingQueue.isNotEmpty;

  /// Early cold-start bootstrap (safe to call in `main()` before login).
  /// Pulls any native pending shared files into the in-memory queue so files
  /// shared while logged out are preserved until authentication completes.
  Future<void> bootstrap() async {
    if (_bootstrapped) return;
    _bootstrapped = true;
    await pullInitialNativeShares();
  }

  /// Queries native Android for any cold-start shared files and ingests them.
  Future<List<SharedDocumentItem>> pullInitialNativeShares() async {
    final accepted = <SharedDocumentItem>[];
    try {
      final rawList = await _channel.invokeMethod<List<dynamic>>(
        'getInitialSharedFiles',
      );
      if (rawList != null && rawList.isNotEmpty) {
        for (final entry in rawList) {
          final path = entry?.toString();
          if (path != null && path.isNotEmpty) {
            final status = await ingestFilePath(path, emitToStream: false);
            if (status == ShareIngestionStatus.accepted &&
                _pendingQueue.isNotEmpty) {
              accepted.add(_pendingQueue.last);
            }
          }
        }
        return accepted;
      }
    } catch (_) {
      // Fallback to legacy single-image channel method if needed.
    }

    try {
      final legacyPath = await _channel.invokeMethod<String>(
        'getInitialSharedImage',
      );
      if (legacyPath != null && legacyPath.isNotEmpty) {
        final status = await ingestFilePath(legacyPath, emitToStream: false);
        if (status == ShareIngestionStatus.accepted &&
            _pendingQueue.isNotEmpty) {
          accepted.add(_pendingQueue.last);
        }
      }
    } catch (e) {
      debugPrint('ShareReceiptService.pullInitialNativeShares error: $e');
    }
    return accepted;
  }

  /// Backward-compatible helper used by callers expecting a single path.
  Future<String?> consumeInitialSharedImage() async {
    await pullInitialNativeShares();
    final next = takeNextPendingDocument();
    return next?.path;
  }

  /// Pops and returns the next buffered shared document, or `null` if empty.
  SharedDocumentItem? takeNextPendingDocument() {
    if (_pendingQueue.isEmpty) return null;
    return _pendingQueue.removeAt(0);
  }

  /// Drains all buffered shared documents in FIFO order.
  List<SharedDocumentItem> takeAllPendingDocuments() {
    if (_pendingQueue.isEmpty) return const <SharedDocumentItem>[];
    final items = List<SharedDocumentItem>.from(_pendingQueue);
    _pendingQueue.clear();
    return items;
  }

  /// Re-queues an item at the front (e.g., when PIN lock is currently active).
  void deferDocument(SharedDocumentItem item) {
    if (_pendingQueue.any((e) => e.sha256Hash == item.sha256Hash)) return;
    _pendingQueue.insert(0, item);
  }

  /// Validates, hashes (SHA-256), deduplicates, and enqueues/emits [filePath].
  Future<ShareIngestionStatus> ingestFilePath(
    String filePath, {
    bool emitToStream = true,
  }) async {
    final mime = detectSupportedMimeType(filePath);
    if (mime == null) {
      await TempFileCleaner.deleteIfManaged(filePath);
      return ShareIngestionStatus.invalidFile;
    }

    final file = File(filePath);
    if (!file.existsSync()) {
      return ShareIngestionStatus.invalidFile;
    }

    Uint8List bytes;
    try {
      bytes = file.readAsBytesSync();
    } catch (_) {
      return ShareIngestionStatus.invalidFile;
    }
    if (bytes.isEmpty) {
      await TempFileCleaner.deleteIfManaged(filePath);
      return ShareIngestionStatus.invalidFile;
    }

    final now = DateTime.now();
    _pruneExpiredHashes(now);

    final hash = sha256.convert(bytes).toString();
    if (_recentHashes.containsKey(hash)) {
      // Duplicate file: clean up the newly copied temp file safely
      await TempFileCleaner.deleteIfManaged(filePath);
      return ShareIngestionStatus.duplicate;
    }

    _recentHashes[hash] = now;
    final item = SharedDocumentItem(
      path: filePath,
      mimeType: mime,
      sha256Hash: hash,
      receivedAt: now,
    );

    if (emitToStream && _sharedItemController.hasListener) {
      _sharedItemController.add(item);
    } else {
      _pendingQueue.add(item);
    }
    return ShareIngestionStatus.accepted;
  }

  /// Detects supported MIME type (`image/jpeg`, `image/png`, `image/webp`,
  /// `application/pdf`) or returns `null` if unsupported.
  static String? detectSupportedMimeType(String path) {
    final lower = path.trim().toLowerCase();
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    return null;
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onSharedFiles') {
      final args = call.arguments;
      if (args is List) {
        for (final entry in args) {
          final path = entry?.toString();
          if (path != null && path.isNotEmpty) {
            await ingestFilePath(path, emitToStream: true);
          }
        }
      }
    } else if (call.method == 'onSharedImage') {
      final path = call.arguments as String?;
      if (path != null && path.isNotEmpty) {
        await ingestFilePath(path, emitToStream: true);
      }
    }
  }

  void _pruneExpiredHashes(DateTime now) {
    final cutoff = now.subtract(_deduplicationWindow);
    _recentHashes.removeWhere((_, seenAt) => seenAt.isBefore(cutoff));
    while (_recentHashes.length > 50) {
      _recentHashes.remove(_recentHashes.keys.first);
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _pendingQueue.clear();
    _recentHashes.clear();
    _bootstrapped = false;
  }
}
