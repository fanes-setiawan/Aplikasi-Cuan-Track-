import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_styles.dart';

/// Official CUAN FLOW — Connected Finance color palette across Light (Rose Pink)
/// and Dark (Dark Emerald) themes.
class CuanFlowColors {
  CuanFlowColors._();

  // Rose Pink Light theme palette
  static const Color rosePink = Color(0xFFE11D62);
  static const Color deepRose = Color(0xFFBE185D);
  static const Color brightRose = Color(0xFFF472B6);
  static const Color softPink = Color(0xFFF9A8D4);

  // Dark Emerald / Classic Emerald palette
  static const Color emerald = Color(0xFF059669);
  static const Color deepEmerald = Color(0xFF047857);
  static const Color brightEmerald = Color(0xFF10B981);
  static const Color emeraldLight = Color(0xFF34D399);
  static const Color mint = Color(0xFF6EE7B7);
  static const Color luminousMint = Color(0xFFA7F3D0);

  // Neutral & canvas tokens
  static const Color white = Color(0xFFFFFFFF);
  static const Color darkInk = Color(0xFF0F172A);
  static const Color darkSplashBg = Color(0xFF111315);
}

enum CuanFlowLogoVariant {
  /// Automatically adapts to active app theme:
  /// - Rose Pink Light -> [rosePink]
  /// - Dark Emerald -> [darkSurface] (Bright Mint & Emerald)
  auto,

  /// Rose Pink palette matching Cuan Track's Light theme (#BE185D, #E11D62, #F472B6, #F9A8D4).
  rosePink,

  /// Classic Emerald palette (#047857, #059669, #6EE7B7).
  color,

  /// Dark-surface high-contrast Bright Mint & Emerald palette (#10B981, #34D399, #6EE7B7, #A7F3D0).
  darkSurface,

  /// Monochrome white.
  white,

  /// Monochrome dark ink.
  dark,
}

/// Vector-accurate CUAN FLOW ("Connected C") geometric brand mark.
///
/// Shares the exact 0..100 parametric geometry as `assets/brand/*.svg` and
/// `tool/generate_brand_assets.py`. Only colors adapt across light/dark themes;
/// the Connected C shape and proportions never change.
///
/// When [progress] is animated from `0.0` to `1.0` over 2200 ms, it plays the
/// **Connected Motion** choreography:
/// - `0.000..0.182` (0–400 ms): Light nodes emerge around the central control hub
/// - `0.182..0.409` (400–900 ms): Curved flow ribbons approach and begin linking
/// - `0.409..0.636` (900–1400 ms): Curves lock seamlessly into the Connected C mark
/// - `0.636..0.818` (1400–1800 ms): Subtle scale-up & soft glow pulse
/// - `0.818..1.000` (1800–2200 ms): Symbol rests crisp while wordmark fades in
class CuanFlowLogo extends StatelessWidget {
  final double size;
  final CuanFlowLogoVariant variant;

  /// Normalized animation timeline in `[0.0, 1.0]`. Defaults to `1.0` (static).
  final double progress;

  const CuanFlowLogo({
    super.key,
    this.size = 64,
    this.variant = CuanFlowLogoVariant.auto,
    this.progress = 1.0,
  });

  CuanFlowLogoVariant _resolveVariant(BuildContext context) {
    if (variant != CuanFlowLogoVariant.auto) return variant;
    final isDark =
        AppColors.isDark || Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? CuanFlowLogoVariant.darkSurface
        : CuanFlowLogoVariant.rosePink;
  }

  @override
  Widget build(BuildContext context) {
    final resolvedVariant = _resolveVariant(context);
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
              variant: resolvedVariant,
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
    this.variant = CuanFlowLogoVariant.rosePink,
    this.progress = 1.0,
    this.glowIntensity = 0.0,
  });

  bool get _isChromatic =>
      variant == CuanFlowLogoVariant.rosePink ||
      variant == CuanFlowLogoVariant.color ||
      variant == CuanFlowLogoVariant.darkSurface ||
      variant == CuanFlowLogoVariant.auto;

  bool get _isDarkSurface => variant == CuanFlowLogoVariant.darkSurface;
  bool get _isRosePink =>
      variant == CuanFlowLogoVariant.rosePink ||
      variant == CuanFlowLogoVariant.auto;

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

    // Resolve chromatic tokens per theme variant (geometry never changes)
    final Color outerBright;
    final Color outerDeep;
    final Color innerStart;
    final Color innerEnd;
    final Color chromaticHub;
    final Color glowInner;

    if (_isDarkSurface) {
      outerBright = CuanFlowColors.emeraldLight;
      outerDeep = CuanFlowColors.brightEmerald;
      innerStart = CuanFlowColors.luminousMint;
      innerEnd = CuanFlowColors.mint;
      chromaticHub = CuanFlowColors.mint;
      glowInner = CuanFlowColors.mint;
    } else if (_isRosePink) {
      outerBright = CuanFlowColors.rosePink;
      outerDeep = CuanFlowColors.deepRose;
      innerStart = CuanFlowColors.softPink;
      innerEnd = CuanFlowColors.brightRose;
      chromaticHub = CuanFlowColors.rosePink;
      glowInner = CuanFlowColors.softPink;
    } else {
      outerBright = CuanFlowColors.emerald;
      outerDeep = CuanFlowColors.deepEmerald;
      innerStart = CuanFlowColors.mint;
      innerEnd = CuanFlowColors.brightEmerald;
      chromaticHub = CuanFlowColors.emerald;
      glowInner = CuanFlowColors.mint;
    }

    // 0. Soft radial glow during Phase 4 (1400..1800ms)
    if (glowIntensity > 0.01 && _isChromatic) {
      final glowRadius = 52.0 * u * (0.92 + 0.12 * glowIntensity);
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            glowInner.withValues(
              alpha: (_isDarkSurface ? 0.42 : 0.36) * glowIntensity,
            ),
            outerBright.withValues(
              alpha: (_isDarkSurface ? 0.18 : 0.14) * glowIntensity,
            ),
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
        case CuanFlowLogoVariant.auto:
        case CuanFlowLogoVariant.rosePink:
        case CuanFlowLogoVariant.color:
        case CuanFlowLogoVariant.darkSurface:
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
        startColor: outerBright,
        endColor: outerDeep,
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
      // so both arms converge and lock at the left spine (180°).
      final upperSweep = -146.0 * flowPhase;
      final upperPaint = makeArcPaint(
        strokeWidth: outerStroke,
        startColor: outerDeep,
        endColor: outerBright,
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

      // 3. Inner connected flow arc: 116° -> 304° (sweep +188°)
      final innerProgress = Curves.easeInOutCubic.transform(
        _segment(progress, 0.22, 0.636),
      );
      if (innerProgress > 0.001) {
        final innerSweep = 188.0 * innerProgress;
        final innerPaint = makeArcPaint(
          strokeWidth: innerStroke,
          startColor: innerStart,
          endColor: innerEnd,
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
        final innerNode = _polar(
          center,
          innerR + convergenceOffset * 0.65,
          116.0,
        );

        final outerDot = Paint()
          ..color =
              (_isChromatic
                      ? outerBright
                      : variant == CuanFlowLogoVariant.white
                      ? CuanFlowColors.white
                      : CuanFlowColors.darkInk)
                  .withValues(alpha: nodeAlpha);
        final innerDot = Paint()
          ..color =
              (_isChromatic
                      ? innerStart
                      : variant == CuanFlowLogoVariant.white
                      ? CuanFlowColors.white
                      : CuanFlowColors.darkInk)
                  .withValues(alpha: nodeAlpha);

        final dotR = (outerStroke * 0.48) * (0.55 + 0.45 * nodePhase);
        final innerDotR = (innerStroke * 0.48) * (0.55 + 0.45 * nodePhase);

        canvas.drawCircle(upperNode, dotR, outerDot);
        canvas.drawCircle(lowerNode, dotR, outerDot);
        canvas.drawCircle(innerNode, innerDotR, innerDot);
      }
    }

    // 5. Central Control Hub node — present from t=0ms to seamlessly continue
    // the native splash seed dot with zero visual jump.
    final hubPos = Offset.lerp(
      Offset(offsetX + 50.0 * u, offsetY + 50.0 * u),
      hubCenter,
      approachPhase,
    )!;
    final hubColor = switch (variant) {
      CuanFlowLogoVariant.auto ||
      CuanFlowLogoVariant.rosePink ||
      CuanFlowLogoVariant.color ||
      CuanFlowLogoVariant.darkSurface => chromaticHub,
      CuanFlowLogoVariant.white => CuanFlowColors.white,
      CuanFlowLogoVariant.dark => CuanFlowColors.darkInk,
    };

    // Soft halo around the seed hub at t=0..0.35 (matches native splash seed)
    if (progress < 0.35 && _isChromatic) {
      final haloAlpha = (1.0 - _segment(progress, 0.15, 0.35)) * 0.25;
      if (haloAlpha > 0.01) {
        canvas.drawCircle(
          hubPos,
          hubR * 1.95,
          Paint()..color = innerStart.withValues(alpha: haloAlpha),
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
    this.variant = CuanFlowLogoVariant.auto,
    this.primaryTextColor,
    this.accentTextColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark =
        AppColors.isDark || Theme.of(context).brightness == Brightness.dark;
    final firstText = uppercase ? 'CUAN ' : 'Cuan ';
    final secondText = uppercase ? 'TRACK' : 'Track';
    final letterSpacing = uppercase ? 2.2 : -0.4;
    final defaultAccent = isDark
        ? CuanFlowColors.mint
        : CuanFlowColors.rosePink;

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
                style: TextStyle(color: accentTextColor ?? defaultAccent),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
