import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Consistent custom mascot avatar for "Asisten Keuangan" used across the chat
/// header, welcome screen, chat bubbles, Profile screen, and Home top bar.
/// Adapts automatically to both Rose Pink Light and Dark Emerald themes.
class AssistantAvatar extends StatelessWidget {
  final double size;
  final bool showGlow;

  const AssistantAvatar({super.key, this.size = 38, this.showGlow = false});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isLight = AppColors.isLight;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: isLight
            ? const LinearGradient(
                colors: [Color(0xFFFFE4F0), Color(0xFFFBCFE8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(
                colors: [Color(0xFF0E3B2E), Color(0xFF09251D)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
        border: Border.all(
          color: AppColors.emeraldBorder,
          width: size >= 56 ? 1.8 : 1.2,
        ),
        boxShadow: showGlow
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(
                    alpha: isLight ? 0.24 : 0.30,
                  ),
                  blurRadius: 24,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: ClipOval(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.square(size),
            painter: _AssistantMascotPainter(
              isLight: isLight,
              primary: AppColors.primary,
              accent: AppColors.emeraldBright,
            ),
          ),
        ),
      ),
    );
  }
}

class _AssistantMascotPainter extends CustomPainter {
  final bool isLight;
  final Color primary;
  final Color accent;

  const _AssistantMascotPainter({
    required this.isLight,
    required this.primary,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;

    // 1. Friendly shoulders / collar silhouette at bottom
    final bodyPaint = Paint()..color = primary;
    final bodyRect = Rect.fromCenter(
      center: Offset(cx, h * 0.94),
      width: w * 0.68,
      height: h * 0.38,
    );
    canvas.drawOval(bodyRect, bodyPaint);

    // Subtle collar V-trim
    final collarPaint = Paint()
      ..color = isLight ? const Color(0xFFFFF5F9) : const Color(0xFF10B981)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.045).clamp(1.0, 3.0)
      ..strokeCap = StrokeCap.round;
    final collarPath = Path()
      ..moveTo(cx - w * 0.12, h * 0.78)
      ..lineTo(cx, h * 0.88)
      ..lineTo(cx + w * 0.12, h * 0.78);
    canvas.drawPath(collarPath, collarPaint);

    // 2. Warm rounded face
    final facePaint = Paint()
      ..color = isLight ? const Color(0xFFFFF7F0) : const Color(0xFFF3E4D4);
    final faceCenter = Offset(cx, h * 0.52);
    final faceRadius = w * 0.26;
    canvas.drawCircle(faceCenter, faceRadius, facePaint);

    // Soft rosy cheeks
    final cheekPaint = Paint()
      ..color = (isLight ? const Color(0xFFFF6B9D) : const Color(0xFF34D399))
          .withValues(alpha: 0.28);
    canvas.drawCircle(Offset(cx - w * 0.145, h * 0.575), w * 0.048, cheekPaint);
    canvas.drawCircle(Offset(cx + w * 0.145, h * 0.575), w * 0.048, cheekPaint);

    // 3. Modern Javanese blangkon-inspired cap (clean geometric dome + pleated band)
    final hatBasePaint = Paint()
      ..color = isLight ? const Color(0xFF9F1239) : const Color(0xFF065F46);
    final hatArcRect = Rect.fromCenter(
      center: Offset(cx, h * 0.43),
      width: w * 0.56,
      height: h * 0.38,
    );
    canvas.drawArc(hatArcRect, math.pi, math.pi, true, hatBasePaint);

    // Pleated batik headband band across forehead
    final bandPaint = Paint()
      ..color = isLight ? const Color(0xFFE11D62) : const Color(0xFF10B981);
    final bandRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, h * 0.405),
        width: w * 0.58,
        height: h * 0.105,
      ),
      Radius.circular(w * 0.05),
    );
    canvas.drawRRect(bandRRect, bandPaint);

    // Subtle diagonal gold/warm batik accent stripes on the band
    final stripePaint = Paint()
      ..color = const Color(0xFFFDE68A).withValues(alpha: 0.85)
      ..strokeWidth = (w * 0.025).clamp(0.8, 2.0)
      ..strokeCap = StrokeCap.round;
    for (final dx in [-0.14, -0.04, 0.06, 0.16]) {
      canvas.drawLine(
        Offset(cx + w * dx - w * 0.03, h * 0.435),
        Offset(cx + w * dx + w * 0.02, h * 0.375),
        stripePaint,
      );
    }

    // 4. Expressive friendly eyes
    final eyePaint = Paint()
      ..color = isLight ? const Color(0xFF1F1722) : const Color(0xFF0F172A);
    final eyeRadius = (w * 0.036).clamp(1.2, 4.0);
    canvas.drawCircle(Offset(cx - w * 0.095, h * 0.525), eyeRadius, eyePaint);
    canvas.drawCircle(Offset(cx + w * 0.095, h * 0.525), eyeRadius, eyePaint);

    // Tiny eye highlights
    final glintPaint = Paint()..color = Colors.white;
    final glintRadius = (w * 0.013).clamp(0.5, 1.6);
    canvas.drawCircle(
      Offset(cx - w * 0.086, h * 0.515),
      glintRadius,
      glintPaint,
    );
    canvas.drawCircle(
      Offset(cx + w * 0.104, h * 0.515),
      glintRadius,
      glintPaint,
    );

    // 5. Warm welcoming smile
    final smilePaint = Paint()
      ..color = isLight ? const Color(0xFF881337) : const Color(0xFF064E3B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.036).clamp(1.1, 3.0)
      ..strokeCap = StrokeCap.round;
    final smileRect = Rect.fromCenter(
      center: Offset(cx, h * 0.575),
      width: w * 0.19,
      height: h * 0.11,
    );
    canvas.drawArc(
      smileRect,
      0.15 * math.pi,
      0.70 * math.pi,
      false,
      smilePaint,
    );

    // 6. Small golden coin sparkle emblem on top-right
    final coinPaint = Paint()..color = const Color(0xFFF59E0B);
    final coinCenter = Offset(w * 0.78, h * 0.24);
    canvas.drawCircle(coinCenter, w * 0.075, coinPaint);
    final coinInnerPaint = Paint()
      ..color = const Color(0xFFFEF3C7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.018).clamp(0.6, 1.5);
    canvas.drawCircle(coinCenter, w * 0.044, coinInnerPaint);
  }

  @override
  bool shouldRepaint(covariant _AssistantMascotPainter oldDelegate) {
    return oldDelegate.isLight != isLight ||
        oldDelegate.primary != primary ||
        oldDelegate.accent != accent;
  }
}
