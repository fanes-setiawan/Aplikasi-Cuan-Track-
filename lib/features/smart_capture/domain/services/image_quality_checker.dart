import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

class ImageQualityReport {
  /// Mean luminance in `[0, 255]`.
  final double brightness;

  /// Edge-gradient sharpness score (Laplacian variance proxy).
  final double sharpness;

  final bool isTooDark;
  final bool isBlurry;
  final String? warningMessage;

  const ImageQualityReport({
    required this.brightness,
    required this.sharpness,
    required this.isTooDark,
    required this.isBlurry,
    this.warningMessage,
  });

  bool get isAcceptable => !isTooDark && !isBlurry;
}

/// Evaluates receipt photo exposure (brightness) and focus sharpness (blur)
/// purely in Dart so blurry or underexposed photos prompt a retake before OCR.
class ImageQualityChecker {
  static const double minBrightnessThreshold = 42.0;
  static const double minSharpnessThreshold = 18.0;

  final bool useIsolate;

  const ImageQualityChecker({this.useIsolate = true});

  Future<ImageQualityReport> evaluateFile(String imagePath) async {
    final file = File(imagePath);
    if (!await file.exists()) {
      return const ImageQualityReport(
        brightness: 0,
        sharpness: 0,
        isTooDark: true,
        isBlurry: true,
        warningMessage: 'File foto tidak ditemukan. Silakan ambil ulang.',
      );
    }

    final bytes = await file.readAsBytes();
    return evaluateBytes(bytes);
  }

  Future<ImageQualityReport> evaluateBytes(Uint8List bytes) async {
    if (!useIsolate) {
      return _analyzeImageQuality(bytes);
    }
    return compute(_analyzeImageQuality, bytes);
  }
}

ImageQualityReport _analyzeImageQuality(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    return const ImageQualityReport(
      brightness: 0,
      sharpness: 0,
      isTooDark: true,
      isBlurry: true,
      warningMessage: 'Gambar tidak dapat dibaca. Silakan ambil ulang.',
    );
  }

  // Downsample to <= 320px wide for fast (<40ms) deterministic evaluation.
  final sample = decoded.width > 320
      ? img.copyResize(decoded, width: 320)
      : decoded;

  final w = sample.width;
  final h = sample.height;
  if (w < 4 || h < 4) {
    return const ImageQualityReport(
      brightness: 0,
      sharpness: 0,
      isTooDark: true,
      isBlurry: true,
      warningMessage: 'Resolusi foto terlalu kecil. Silakan ambil ulang.',
    );
  }

  // Build grayscale luminance buffer
  final luma = List<double>.filled(w * h, 0.0);
  double lumaSum = 0.0;
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      final p = sample.getPixel(x, y);
      final v = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
      luma[y * w + x] = v;
      lumaSum += v;
    }
  }
  final brightness = lumaSum / (w * h);

  // Compute discrete 4-neighbor Laplacian variance as sharpness metric
  double lapSum = 0.0;
  double lapSqSum = 0.0;
  int count = 0;
  for (int y = 1; y < h - 1; y++) {
    final row = y * w;
    for (int x = 1; x < w - 1; x++) {
      final center = luma[row + x];
      final lap =
          luma[row - w + x] +
          luma[row + w + x] +
          luma[row + x - 1] +
          luma[row + x + 1] -
          4.0 * center;
      lapSum += lap;
      lapSqSum += lap * lap;
      count++;
    }
  }
  final meanLap = count > 0 ? lapSum / count : 0.0;
  final lapVariance = count > 0
      ? (lapSqSum / count) - (meanLap * meanLap)
      : 0.0;
  // Normalize to intuitive 0..100+ sharpness score via sqrt(variance)
  final sharpness = lapVariance > 0 ? _fastSqrt(lapVariance) : 0.0;

  final isTooDark = brightness < ImageQualityChecker.minBrightnessThreshold;
  final isBlurry = sharpness < ImageQualityChecker.minSharpnessThreshold;

  String? warning;
  if (isTooDark && isBlurry) {
    warning =
        'Foto terlalu gelap dan kurang fokus. Nyalakan flash lalu ambil ulang.';
  } else if (isTooDark) {
    warning =
        'Foto terlalu gelap. Nyalakan flash atau cari pencahayaan lebih terang.';
  } else if (isBlurry) {
    warning =
        'Foto tampak buram. Ketuk layar untuk fokus lalu ambil ulang agar teks terbaca jelas.';
  }

  return ImageQualityReport(
    brightness: brightness,
    sharpness: sharpness,
    isTooDark: isTooDark,
    isBlurry: isBlurry,
    warningMessage: warning,
  );
}

double _fastSqrt(double value) {
  if (value <= 0) return 0;
  double x = value;
  for (int i = 0; i < 12; i++) {
    x = 0.5 * (x + value / x);
  }
  return x;
}
