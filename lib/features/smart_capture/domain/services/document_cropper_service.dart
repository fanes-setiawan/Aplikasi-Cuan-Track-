import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

class _CropRequest {
  final Uint8List bytes;
  final double leftFrac;
  final double topFrac;
  final double widthFrac;
  final double heightFrac;

  const _CropRequest({
    required this.bytes,
    required this.leftFrac,
    required this.topFrac,
    required this.widthFrac,
    required this.heightFrac,
  });
}

/// Crops a captured receipt photo conservatively to the guided document framing
/// rectangle, keeping a safety margin so totals and merchant headers are never
/// clipped. Returns the original path if cropping would be inaccurate or fails.
class DocumentCropperService {
  const DocumentCropperService();

  /// Conservative guide trim preserving 92% width and 90% height so merchant
  /// headers, dates, totals, and reference numbers near edges are never clipped.
  static const Rect defaultGuideFraction = Rect.fromLTWH(
    0.04,
    0.05,
    0.92,
    0.90,
  );

  Future<String> cropToGuide({
    required String sourcePath,
    Rect guideFraction = defaultGuideFraction,
    Directory? outputDirectory,
  }) async {
    try {
      final sourceFile = File(sourcePath);
      if (!await sourceFile.exists()) return sourcePath;
      final bytes = await sourceFile.readAsBytes();

      final croppedBytes = await compute(
        _cropBytesToGuide,
        _CropRequest(
          bytes: bytes,
          leftFrac: guideFraction.left.clamp(0.0, 0.4),
          topFrac: guideFraction.top.clamp(0.0, 0.4),
          widthFrac: guideFraction.width.clamp(0.3, 1.0),
          heightFrac: guideFraction.height.clamp(0.3, 1.0),
        ),
      );

      if (croppedBytes == null || croppedBytes.isEmpty) {
        return sourcePath;
      }

      final dir = outputDirectory ?? await getTemporaryDirectory();
      final outPath =
          '${dir.path}/cropped_receipt_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final outFile = File(outPath);
      await outFile.writeAsBytes(croppedBytes, flush: true);
      return outFile.path;
    } catch (_) {
      return sourcePath;
    }
  }
}

Uint8List? _cropBytesToGuide(_CropRequest req) {
  final decoded = img.decodeImage(req.bytes);
  if (decoded == null) return null;

  // Bake EXIF orientation first so portrait camera photos crop accurately
  final oriented = img.bakeOrientation(decoded);
  final w = oriented.width;
  final h = oriented.height;
  if (w < 200 || h < 200) return null;

  final x = (w * req.leftFrac).round().clamp(0, w - 1);
  final y = (h * req.topFrac).round().clamp(0, h - 1);
  final cw = (w * req.widthFrac).round().clamp(1, w - x);
  final ch = (h * req.heightFrac).round().clamp(1, h - y);

  if (cw < 120 || ch < 120) return null;

  final cropped = img.copyCrop(oriented, x: x, y: y, width: cw, height: ch);

  // Resize oversized 12MP+ camera shots to max 1600px wide for fast Gemini upload
  final optimized = cropped.width > 1600
      ? img.copyResize(cropped, width: 1600)
      : cropped;

  return Uint8List.fromList(img.encodeJpg(optimized, quality: 88));
}
