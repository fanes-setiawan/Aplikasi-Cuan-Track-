import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_styles.dart';

/// Official CUAN FLOW — Connected Finance color palette.
class CuanFlowColors {
  CuanFlowColors._();

  static const Color emerald = Color(0xFF059669);
  static const Color deepEmerald = Color(0xFF047857);
  static const Color brightEmerald = Color(0xFF10B981);
  static const Color mint = Color(0xFF6EE7B7);
  static const Color white = Color(0xFFFFFFFF);
  static const Color darkInk = Color(0xFF0F172A);
}

enum CuanFlowLogoVariant { color, white, dark }

/// Vector-accurate CUAN FLOW ("Connected C") geometric brand mark.
///
/// Shares the exact 0..100 parametric geometry as `assets/brand/*.svg` and
/// `tool/generate_brand_assets.py`.
///
/// When [progress] is animated from `0.0` to `1.0` over 2200 ms, it plays the
/// **Connected Motion** choreography:
/// - `0.000..0.182` (0–400 ms): Light nodes emerge around the central control hub
/// - `0.182..0.409` (400–900 ms): Curved flow ribbons approach and begin linking
/// - `0.409..0.636` (900–1400 ms): Curves lock seamlessly into the Connected C mark
/// - `0.636..0.818` (1400–1800 ms): Subtle scale-up & soft emerald glow pulse
/// - `0.818..1.000` (1800–2200 ms): Symbol rests crisp while wordmark fades in
class CuanFlowLogo extends StatelessWidget {
  final double size;
  final CuanFlowLogoVariant variant;

  /// Normalized animation timeline in `[0.0, 1.0]`. Defaults to `1.0` (static).
  final double progress;

  const CuanFlowLogo({
    super.key,
    this.size = 64,
    this.variant = CuanFlowLogoVariant.color,
    this.progress = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final t = progress.clamp(0.0, 1.0);
    // Phase 4 (1400–1800ms => 0.636..0.818): subtle scale-up pulse 1.0 -> 1.045 -> 1.0
    double scale = 1.0;
    double glow = 0.0;
    if (t > 0.636 && t < 0.818) {
      final phase = (t - 0.636) / (0.818 - 0.636);
      final pulse = math.sin(phase * math.pi);
      scale = 1.0 + 0.045 * pulse;
      glow = pulse;
    }

    return RepaintBoundary(
      child: Transform.scale(
        scale: scale,
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: CuanFlowLogoPainter(
              variant: variant,
              progress: t,
              glowIntensity: glow,
            ),
          ),
        ),
      ),
    );
  }
}

class CuanFlowLogoPainter extends CustomPainter {
  final CuanFlowLogoVariant variant;
  final double progress;
  final double glowIntensity;

  const CuanFlowLogoPainter({
    this.variant = CuanFlowLogoVariant.color,
    this.progress = 1.0,
    this.glowIntensity = 0.0,
  });

  static double _segment(double value, double start, double end) {
    if (value <= start) return 0.0;
    if (value >= end) return 1.0;
    return (value - start) / (end - start);
  }

  static Offset _polar(Offset c, double r, double deg) {
    final rad = deg * math.pi / 180.0;
    return Offset(c.dx + r * math.cos(rad), c.dy + r * math.sin(rad));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.shortestSide / 100.0;
    final offsetX = (size.width - size.shortestSide) / 2.0;
    final offsetY = (size.height - size.shortestSide) / 2.0;

    final center = Offset(offsetX + 52.2 * u, offsetY + 50.0 * u);
    final hubCenter = Offset(offsetX + 54.4 * u, offsetY + 50.0 * u);

    final outerR = 33.5 * u;
    final outerStroke = 10.8 * u;
    final innerR = 19.6 * u;
    final innerStroke = 7.8 * u;
    final hubR = 6.6 * u;

    // Connected Motion phase curves
    final nodePhase = Curves.easeOutCubic.transform(
      _segment(progress, 0.0, 0.182),
    );
    // Arcs trace continuously across 400..1400ms (0.182..0.636)
    final flowPhase = Curves.easeInOutCubic.transform(
      _segment(progress, 0.182, 0.636),
    );
    // Subtle orbital convergence during 400..900ms (0.182..0.409)
    final approachPhase = Curves.easeOutCubic.transform(
      _segment(progress, 0.182, 0.409),
    );
    final convergenceOffset = (1.0 - approachPhase) * 3.6 * u;

    // 0. Soft radial emerald/mint glow during Phase 4 (1400..1800ms)
    if (glowIntensity > 0.01 && variant == CuanFlowLogoVariant.color) {
      final glowRadius = 52.0 * u * (0.92 + 0.12 * glowIntensity);
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            CuanFlowColors.mint.withValues(alpha: 0.34 * glowIntensity),
            CuanFlowColors.emerald.withValues(alpha: 0.12 * glowIntensity),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: glowRadius));
      canvas.drawCircle(center, glowRadius, glowPaint);
    }

    final outerRect = Rect.fromCircle(
      center: center,
      radius: outerR + convergenceOffset,
    );
    final innerRect = Rect.fromCircle(
      center: center,
      radius: innerR + convergenceOffset * 0.65,
    );

    // Resolve palette per variant
    Paint makeArcPaint({
      required double strokeWidth,
      required Color startColor,
      required Color endColor,
      required Alignment begin,
      required Alignment end,
      double monochromeAlpha = 1.0,
    }) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true;

      switch (variant) {
        case CuanFlowLogoVariant.color:
          paint.shader = LinearGradient(
            begin: begin,
            end: end,
            colors: [startColor, endColor],
          ).createShader(Rect.fromLTWH(offsetX, offsetY, 100 * u, 100 * u));
        case CuanFlowLogoVariant.white:
          paint.color = CuanFlowColors.white.withValues(alpha: monochromeAlpha);
        case CuanFlowLogoVariant.dark:
          paint.color = CuanFlowColors.darkInk.withValues(
            alpha: monochromeAlpha,
          );
      }
      return paint;
    }

    // 1. Lower outer flow arc: 38° -> 184° (sweep +146° clockwise)
    if (flowPhase > 0.001) {
      final lowerSweep = 146.0 * flowPhase;
      final lowerPaint = makeArcPaint(
        strokeWidth: outerStroke,
        startColor: CuanFlowColors.emerald,
        endColor: CuanFlowColors.deepEmerald,
        begin: const Alignment(0.75, 0.75),
        end: const Alignment(-0.7, 0.0),
      );
      canvas.drawArc(
        outerRect,
        38.0 * math.pi / 180.0,
        lowerSweep * math.pi / 180.0,
        false,
        lowerPaint,
      );

      // 2. Upper outer flow arc: draws counter-clockwise from 322° -> 176°
      // so both arms converge and lock at the left spine (180°)!
      final upperSweep = -146.0 * flowPhase;
      final upperPaint = makeArcPaint(
        strokeWidth: outerStroke,
        startColor: CuanFlowColors.deepEmerald,
        endColor: CuanFlowColors.emerald,
        begin: const Alignment(-0.7, 0.0),
        end: const Alignment(0.75, -0.75),
      );
      canvas.drawArc(
        outerRect,
        322.0 * math.pi / 180.0,
        upperSweep * math.pi / 180.0,
        false,
        upperPaint,
      );

      // 3. Inner Mint connected flow arc: 116° -> 304° (sweep +188°)
      final innerProgress = Curves.easeInOutCubic.transform(
        _segment(progress, 0.22, 0.636),
      );
      if (innerProgress > 0.001) {
        final innerSweep = 188.0 * innerProgress;
        final innerPaint = makeArcPaint(
          strokeWidth: innerStroke,
          startColor: CuanFlowColors.mint,
          endColor: CuanFlowColors.brightEmerald,
          begin: const Alignment(-0.5, 0.5),
          end: const Alignment(0.65, -0.6),
          monochromeAlpha: variant == CuanFlowLogoVariant.white ? 0.78 : 0.68,
        );
        canvas.drawArc(
          innerRect,
          116.0 * math.pi / 180.0,
          innerSweep * math.pi / 180.0,
          false,
          innerPaint,
        );
      }
    }

    // 4. Phase 1–2 emerging light nodes (fade smoothly into the joined ribbons)
    if (progress < 0.55) {
      final nodeExit = 1.0 - _segment(progress, 0.36, 0.55);
      final nodeAlpha = (nodePhase * nodeExit).clamp(0.0, 1.0);
      if (nodeAlpha > 0.01) {
        final upperNode = _polar(center, outerR + convergenceOffset, 322.0);
        final lowerNode = _polar(center, outerR + convergenceOffset, 38.0);
        final mintNode = _polar(
          center,
          innerR + convergenceOffset * 0.65,
          116.0,
        );

        final emeraldDot = Paint()
          ..color =
              (variant == CuanFlowLogoVariant.color
                      ? CuanFlowColors.emerald
                      : variant == CuanFlowLogoVariant.white
                      ? CuanFlowColors.white
                      : CuanFlowColors.darkInk)
                  .withValues(alpha: nodeAlpha);
        final mintDot = Paint()
          ..color =
              (variant == CuanFlowLogoVariant.color
                      ? CuanFlowColors.mint
                      : variant == CuanFlowLogoVariant.white
                      ? CuanFlowColors.white
                      : CuanFlowColors.darkInk)
                  .withValues(alpha: nodeAlpha);

        final dotR = (outerStroke * 0.48) * (0.55 + 0.45 * nodePhase);
        final innerDotR = (innerStroke * 0.48) * (0.55 + 0.45 * nodePhase);

        canvas.drawCircle(upperNode, dotR, emeraldDot);
        canvas.drawCircle(lowerNode, dotR, emeraldDot);
        canvas.drawCircle(mintNode, innerDotR, mintDot);
      }
    }

    // 5. Central Control Hub node — present from t=0ms to seamlessly continue
    // the native splash seed dot with zero visual jump!
    final hubPos = Offset.lerp(
      Offset(offsetX + 50.0 * u, offsetY + 50.0 * u),
      hubCenter,
      approachPhase,
    )!;
    final hubColor = switch (variant) {
      CuanFlowLogoVariant.color => CuanFlowColors.emerald,
      CuanFlowLogoVariant.white => CuanFlowColors.white,
      CuanFlowLogoVariant.dark => CuanFlowColors.darkInk,
    };

    // Soft mint halo around the seed hub at t=0..0.35 (matches native splash seed)
    if (progress < 0.35 && variant == CuanFlowLogoVariant.color) {
      final haloAlpha = (1.0 - _segment(progress, 0.15, 0.35)) * 0.25;
      if (haloAlpha > 0.01) {
        canvas.drawCircle(
          hubPos,
          hubR * 1.95,
          Paint()..color = CuanFlowColors.mint.withValues(alpha: haloAlpha),
        );
      }
    }

    canvas.drawCircle(hubPos, hubR, Paint()..color = hubColor);
  }

  @override
  bool shouldRepaint(covariant CuanFlowLogoPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.glowIntensity != glowIntensity ||
        oldDelegate.variant != variant;
  }
}

/// Consistent inline brand header pairing [CuanFlowLogo] with the Cuan Track wordmark.
class CuanFlowBrandHeader extends StatelessWidget {
  final double logoSize;
  final double fontSize;
  final bool uppercase;
  final CuanFlowLogoVariant variant;
  final Color? primaryTextColor;
  final Color? accentTextColor;

  const CuanFlowBrandHeader({
    super.key,
    this.logoSize = 26,
    this.fontSize = 18,
    this.uppercase = false,
    this.variant = CuanFlowLogoVariant.color,
    this.primaryTextColor,
    this.accentTextColor,
  });

  @override
  Widget build(BuildContext context) {
    final firstText = uppercase ? 'CUAN ' : 'Cuan ';
    final secondText = uppercase ? 'TRACK' : 'Track';
    final letterSpacing = uppercase ? 2.2 : -0.4;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        CuanFlowLogo(size: logoSize, variant: variant),
        SizedBox(width: logoSize * 0.28),
        RichText(
          text: TextSpan(
            style: AppStyles.heading2.copyWith(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              letterSpacing: letterSpacing,
            ),
            children: [
              TextSpan(
                text: firstText,
                style: TextStyle(
                  color: primaryTextColor ?? AppColors.textPrimary,
                ),
              ),
              TextSpan(
                text: secondText,
                style: TextStyle(
                  color: accentTextColor ?? CuanFlowColors.emerald,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
