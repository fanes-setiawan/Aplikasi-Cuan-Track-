import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// UI-2.0 living atmospheric background replacing flat single-color screens.
/// Combines a gentle vertical gradient with soft translucent decorative shapes
/// inside a [RepaintBoundary] so text readability and 60fps scrolling stay crisp.
class AppCanvasBackground extends StatelessWidget {
  final Widget child;

  const AppCanvasBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(gradient: AppColors.canvasGradient),
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _AmbientBackdropPainter(
                  orbPrimary: AppColors.ambientOrbPrimary,
                  orbSecondary: AppColors.ambientOrbSecondary,
                  orbWarm: AppColors.ambientOrbWarm,
                  isLight: AppColors.isLight,
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _AmbientBackdropPainter extends CustomPainter {
  final Color orbPrimary;
  final Color orbSecondary;
  final Color orbWarm;
  final bool isLight;

  _AmbientBackdropPainter({
    required this.orbPrimary,
    required this.orbSecondary,
    required this.orbWarm,
    required this.isLight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Top-right soft radial bloom
    final topRightCenter = Offset(size.width * 0.88, size.height * 0.06);
    final topRightRadius = size.width * 0.62;
    final topRightPaint = Paint()
      ..shader =
          RadialGradient(
            colors: [orbPrimary, orbPrimary.withValues(alpha: 0.0)],
            stops: const [0.0, 1.0],
          ).createShader(
            Rect.fromCircle(center: topRightCenter, radius: topRightRadius),
          );
    canvas.drawCircle(topRightCenter, topRightRadius, topRightPaint);

    // Mid-left cool lavender/cobalt ambient balance orb
    final midLeftCenter = Offset(size.width * 0.08, size.height * 0.34);
    final midLeftRadius = size.width * 0.54;
    final midLeftPaint = Paint()
      ..shader =
          RadialGradient(
            colors: [orbSecondary, orbSecondary.withValues(alpha: 0.0)],
            stops: const [0.0, 1.0],
          ).createShader(
            Rect.fromCircle(center: midLeftCenter, radius: midLeftRadius),
          );
    canvas.drawCircle(midLeftCenter, midLeftRadius, midLeftPaint);

    // Lower-right subtle warm glow
    final bottomCenter = Offset(size.width * 0.82, size.height * 0.78);
    final bottomRadius = size.width * 0.56;
    final bottomPaint = Paint()
      ..shader =
          RadialGradient(
            colors: [orbWarm, orbWarm.withValues(alpha: 0.0)],
            stops: const [0.0, 1.0],
          ).createShader(
            Rect.fromCircle(center: bottomCenter, radius: bottomRadius),
          );
    canvas.drawCircle(bottomCenter, bottomRadius, bottomPaint);

    // Ultra-subtle geometric contour arc in upper header area
    final arcPaint = Paint()
      ..color = (isLight ? const Color(0x14E11D62) : const Color(0x1210B981))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final arcPath = Path()
      ..moveTo(-24, size.height * 0.14)
      ..quadraticBezierTo(
        size.width * 0.45,
        size.height * 0.04,
        size.width + 24,
        size.height * 0.18,
      );
    canvas.drawPath(arcPath, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _AmbientBackdropPainter oldDelegate) {
    return oldDelegate.orbPrimary != orbPrimary ||
        oldDelegate.orbSecondary != orbSecondary ||
        oldDelegate.orbWarm != orbWarm ||
        oldDelegate.isLight != isLight;
  }
}
