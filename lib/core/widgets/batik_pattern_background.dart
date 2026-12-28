import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Subtle Javanese Batik Kawung geometric ornament rendered behind the chat
/// body. Wrapped in a [RepaintBoundary] so scrolling stays silky-smooth and
/// kept at very low opacity so message readability is never compromised.
class BatikPatternBackground extends StatelessWidget {
  final Widget child;

  const BatikPatternBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isLight = AppColors.isLight;

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _BatikKawungPainter(
                  isLight: isLight,
                  strokeColor: isLight
                      ? const Color(0xFFE11D62).withValues(alpha: 0.055)
                      : const Color(0xFF10B981).withValues(alpha: 0.065),
                  accentColor: isLight
                      ? const Color(0xFFF472B6).withValues(alpha: 0.045)
                      : const Color(0xFF34D399).withValues(alpha: 0.05),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _BatikKawungPainter extends CustomPainter {
  final bool isLight;
  final Color strokeColor;
  final Color accentColor;

  const _BatikKawungPainter({
    required this.isLight,
    required this.strokeColor,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double tileSize = 68.0;
    final outlinePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final fillPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.fill;

    final cols = (size.width / tileSize).ceil() + 1;
    final rows = (size.height / tileSize).ceil() + 1;

    for (int row = 0; row < rows; row++) {
      for (int col = 0; col < cols; col++) {
        final cx = col * tileSize + (row.isOdd ? tileSize * 0.5 : 0);
        final cy = row * tileSize;
        _drawKawungMotif(
          canvas,
          cx,
          cy,
          tileSize * 0.29,
          outlinePaint,
          fillPaint,
        );
      }
    }
  }

  void _drawKawungMotif(
    Canvas canvas,
    double cx,
    double cy,
    double petalRadius,
    Paint outlinePaint,
    Paint fillPaint,
  ) {
    // 4 classic diagonal Kawung petals
    const angles = [
      math.pi * 0.25,
      math.pi * 0.75,
      math.pi * 1.25,
      math.pi * 1.75,
    ];
    for (final angle in angles) {
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(angle);
      final ovalRect = Rect.fromCenter(
        center: Offset(petalRadius * 0.62, 0),
        width: petalRadius * 1.18,
        height: petalRadius * 0.62,
      );
      canvas.drawOval(ovalRect, fillPaint);
      canvas.drawOval(ovalRect, outlinePaint);
      canvas.drawCircle(Offset(petalRadius * 0.82, 0), 1.3, outlinePaint);
      canvas.restore();
    }

    // Center diamond (isen-isen)
    final diamond = Path()
      ..moveTo(cx, cy - 3.5)
      ..lineTo(cx + 3.5, cy)
      ..lineTo(cx, cy + 3.5)
      ..lineTo(cx - 3.5, cy)
      ..close();
    canvas.drawPath(diamond, outlinePaint);
  }

  @override
  bool shouldRepaint(covariant _BatikKawungPainter oldDelegate) {
    return oldDelegate.isLight != isLight ||
        oldDelegate.strokeColor != strokeColor ||
        oldDelegate.accentColor != accentColor;
  }
}
