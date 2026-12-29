import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Safely manages lifecycle cleanup of temporary receipt capture and shared
/// files inside the app's cache/temporary directories.
///
/// Never deletes arbitrary user files outside temporary/cache directories.
class TempFileCleaner {
  TempFileCleaner._();

  static const List<String> _managedPrefixes = <String>[
    'camera_receipt_',
    'cropped_receipt_',
    'shared_receipt_',
    'CAP', // Flutter camera plugin Android capture prefix in cache dir
  ];

  /// Returns true if [filePath] is a managed temporary receipt file inside the
  /// provided [allowedTempRoots] (or system temporary/cache directory).
  static bool isManagedTempFile(
    String filePath, {
    List<String>? allowedTempRoots,
  }) {
    if (filePath.isEmpty) return false;
    final file = File(filePath);
    final name = file.uri.pathSegments.isNotEmpty
        ? file.uri.pathSegments.last
        : '';
    final hasManagedPrefix = _managedPrefixes.any(name.startsWith);
    if (!hasManagedPrefix) return false;

    final normalizedPath = _normalizePath(file.absolute.path);
    final roots = allowedTempRoots ?? <String>[Directory.systemTemp.path];
    for (final root in roots) {
      if (root.isEmpty) continue;
      final normalizedRoot = _normalizePath(root);
      if (normalizedPath.startsWith(normalizedRoot)) {
        return true;
      }
    }
    return normalizedPath.contains('/cache/') ||
        normalizedPath.contains('/tmp/') ||
        normalizedPath.contains('/temp/') ||
        normalizedPath.contains('/var/folders/');
  }

  static String _normalizePath(String path) {
    return path.replaceFirst('/private/var/', '/var/');
  }

  /// Deletes [filePath] only if it is a managed temporary receipt file.
  static Future<bool> deleteIfManaged(
    String? filePath, {
    List<String>? allowedTempRoots,
  }) async {
    if (filePath == null || filePath.isEmpty) return false;
    try {
      final roots = <String>[...?allowedTempRoots, Directory.systemTemp.path];
      try {
        final appTemp = await getTemporaryDirectory();
        roots.add(appTemp.path);
      } catch (_) {
        // Ignore in headless unit tests without path_provider binding.
      }

      if (!isManagedTempFile(filePath, allowedTempRoots: roots)) {
        return false;
      }
      final file = File(filePath);
      if (file.existsSync()) {
        file.deleteSync();
        return true;
      }
    } catch (_) {
      // Best-effort cleanup; never throw on cleanup failure.
    }
    return false;
  }

  /// Sweeps stale managed temp receipt files older than [maxAge] from [directory]
  /// (defaults to app temporary directory).
  static Future<int> sweepStaleFiles({
    Duration maxAge = const Duration(minutes: 15),
    Directory? directory,
  }) async {
    int deleted = 0;
    try {
      final dir = directory ?? await getTemporaryDirectory();
      if (!await dir.exists()) return 0;

      final cutoff = DateTime.now().subtract(maxAge);
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.isNotEmpty
            ? entity.uri.pathSegments.last
            : '';
        if (!_managedPrefixes.any(name.startsWith)) continue;
        try {
          final stat = await entity.stat();
          if (stat.modified.isBefore(cutoff)) {
            await entity.delete();
            deleted++;
          }
        } catch (_) {
          // Skip locked/missing files safely.
        }
      }
    } catch (_) {
      // Ignore in test environments without platform channels.
    }
    return deleted;
  }
}
