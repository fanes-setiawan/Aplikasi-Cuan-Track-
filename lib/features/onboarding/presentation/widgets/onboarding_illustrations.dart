import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/assistant_avatar.dart';
import '../../../../core/widgets/cuan_flow_logo.dart';

/// Fixed uniform stage height across all 3 onboarding slides so swiping never
/// shifts titles, badges, or indicators vertically.
const double kOnboardingIllustrationHeight = 248.0;

/// Shared motion controller wrapper that smoothly runs a subtle 0..1 loop and
/// automatically freezes at a crisp static composition under reduced motion.
class _GentleLoopMotion extends StatefulWidget {
  final Duration duration;
  final double reducedMotionValue;
  final Widget Function(BuildContext context, double t) builder;

  const _GentleLoopMotion({
    this.duration = const Duration(milliseconds: 2800),
    this.reducedMotionValue = 0.5,
    required this.builder,
  });

  @override
  State<_GentleLoopMotion> createState() => _GentleLoopMotionState();
}

class _GentleLoopMotionState extends State<_GentleLoopMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _controller.stop();
      _controller.value = widget.reducedMotionValue;
      _started = true;
    } else if (!_started) {
      _started = true;
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => widget.builder(context, _controller.value),
      ),
    );
  }
}

/// Shared clean stage wrapper for every CUAN FLOW onboarding illustration.
class _OnboardingStage extends StatelessWidget {
  final Widget child;

  const _OnboardingStage({required this.child});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: kOnboardingIllustrationHeight,
      width: double.infinity,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceSection,
          borderRadius: BorderRadius.circular(AppDimens.radiusHero),
          border: Border.all(color: AppColors.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _SubtleOrbitGridPainter(
                  accentColor: AppColors.primary.withValues(
                    alpha: AppColors.isLight ? 0.08 : 0.12,
                  ),
                ),
              ),
            ),
            Padding(padding: const EdgeInsets.all(AppDimens.md), child: child),
          ],
        ),
      ),
    );
  }
}

/// Slide 1 — Smart Capture: clean vector receipt inside camera framing brackets
/// with a gentle horizontal scan line.
class OnboardingSmartCaptureIllustration extends StatelessWidget {
  const OnboardingSmartCaptureIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return _OnboardingStage(
      child: _GentleLoopMotion(
        duration: const Duration(milliseconds: 2400),
        reducedMotionValue: 0.45,
        builder: (context, t) {
          final scanProgress = Curves.easeInOut.transform(t);
          return Center(
            child: SizedBox(
              width: 224,
              height: 196,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Camera framing corner brackets
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _CameraBracketsPainter(color: AppColors.primary),
                    ),
                  ),
                  // Clean receipt card
                  Container(
                    width: 192,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceCard,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.hairlineStrong),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: AppColors.emeraldTint,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.document_scanner_outlined,
                                size: 15,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    height: 7,
                                    width: 72,
                                    decoration: BoxDecoration(
                                      color: AppColors.textPrimary.withValues(
                                        alpha: 0.78,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Container(
                                    height: 5,
                                    width: 48,
                                    decoration: BoxDecoration(
                                      color: AppColors.textMuted.withValues(
                                        alpha: 0.45,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _receiptLine(widthFactor: 0.92, trailingWidth: 34),
                        const SizedBox(height: 7),
                        _receiptLine(widthFactor: 0.74, trailingWidth: 28),
                        const SizedBox(height: 12),
                        Divider(height: 1, color: AppColors.hairline),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                'Total',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppStyles.caption.copyWith(
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              flex: 2,
                              child: Text(
                                'Rp 48.500',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: AppStyles.metaMono.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Gentle translucent scan beam across receipt
                  Positioned(
                    left: 20,
                    right: 20,
                    top: 28 + scanProgress * 136,
                    child: IgnorePointer(
                      child: Container(
                        height: 2.5,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          gradient: LinearGradient(
                            colors: [
                              AppColors.primary.withValues(alpha: 0.0),
                              AppColors.primary.withValues(alpha: 0.85),
                              AppColors.primary.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _receiptLine({
    required double widthFactor,
    required double trailingWidth,
  }) {
    return Row(
      children: [
        Expanded(
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: widthFactor,
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                color: AppColors.textMuted.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Container(
          height: 6,
          width: trailingWidth,
          decoration: BoxDecoration(
            color: AppColors.textSecondary.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ],
    );
  }
}

/// Slide 2 — Smart Import: clean transfer proof flowing directly into the
/// Cuan Flow hub via a connected vector curve.
class OnboardingSmartImportIllustration extends StatelessWidget {
  const OnboardingSmartImportIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return _OnboardingStage(
      child: _GentleLoopMotion(
        duration: const Duration(milliseconds: 2600),
        reducedMotionValue: 0.5,
        builder: (context, t) {
          final pulsePos = Curves.easeInOut.transform(t);
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Source transfer proof card
                  Flexible(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 140),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceCard,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.hairlineStrong),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.ios_share_rounded,
                                size: 14,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'Bukti Transfer',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppStyles.caption.copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Rp 250.000',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppStyles.metaMono.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.emeraldTint,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Siap diperiksa',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppStyles.caption.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                                fontSize: 9.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Animated connected flow bridge
                  SizedBox(
                    width: 56,
                    height: 36,
                    child: CustomPaint(
                      painter: _FlowBridgePainter(
                        color: AppColors.primary,
                        progress: pulsePos,
                      ),
                    ),
                  ),

                  // Cuan Track destination hub
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceCard,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.45),
                        width: 1.6,
                      ),
                      boxShadow: AppColors.cardShadow,
                    ),
                    alignment: Alignment.center,
                    child: const CuanFlowLogo(size: 38),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  _sourceChip(Icons.account_balance_outlined, 'Mobile Banking'),
                  _sourceChip(
                    Icons.account_balance_wallet_outlined,
                    'E-Wallet',
                  ),
                  _sourceChip(Icons.picture_as_pdf_outlined, 'PDF'),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sourceChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.primary),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppStyles.caption.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

/// Slide 3 — Personal Finance: Asisten Keuangan avatar paired with clean
/// budget and savings progress cards (no generic robot emoji or neon glow).
class OnboardingAssistantIllustration extends StatelessWidget {
  const OnboardingAssistantIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return _OnboardingStage(
      child: _GentleLoopMotion(
        duration: const Duration(milliseconds: 3000),
        reducedMotionValue: 0.5,
        builder: (context, t) {
          final dy = math.sin(t * math.pi) * -3.0;
          return Transform.translate(
            offset: Offset(0, dy),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 276),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Assistant insight card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceCard,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.hairlineStrong),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AssistantAvatar(size: 38),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Asisten Keuangan',
                                style: AppStyles.caption.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Pengeluaran bulan ini masih terjaga di bawah anggaran.',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppStyles.caption.copyWith(
                                  color: AppColors.textPrimary,
                                  height: 1.35,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Compact Budget & Savings mini cards
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceCard,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.hairline),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Anggaran',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppStyles.caption.copyWith(
                                        color: AppColors.textSecondary,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '68%',
                                    style: AppStyles.metaMono.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: 0.68,
                                  minHeight: 5,
                                  backgroundColor: AppColors.surfaceElevated,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    AppColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceCard,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.hairline),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: AppColors.positiveTint,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  Icons.savings_outlined,
                                  size: 16,
                                  color: AppColors.positive,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Tabungan',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppStyles.caption.copyWith(
                                        color: AppColors.textSecondary,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                    Text(
                                      'Terarah',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppStyles.caption.copyWith(
                                        color: AppColors.positive,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SubtleOrbitGridPainter extends CustomPainter {
  final Color accentColor;
  const _SubtleOrbitGridPainter({required this.accentColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = accentColor;
    final center = Offset(size.width * 0.5, size.height * 0.5);
    canvas.drawCircle(center, size.shortestSide * 0.42, paint);
    canvas.drawCircle(center, size.shortestSide * 0.68, paint);
  }

  @override
  bool shouldRepaint(covariant _SubtleOrbitGridPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}

class _CameraBracketsPainter extends CustomPainter {
  final Color color;
  const _CameraBracketsPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.78);

    const len = 22.0;
    const r = 14.0;
    final rect = Offset.zero & size;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(rect.left, rect.top + len)
        ..lineTo(rect.left, rect.top + r)
        ..quadraticBezierTo(rect.left, rect.top, rect.left + r, rect.top)
        ..lineTo(rect.left + len, rect.top),
      paint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(rect.right - len, rect.top)
        ..lineTo(rect.right - r, rect.top)
        ..quadraticBezierTo(rect.right, rect.top, rect.right, rect.top + r)
        ..lineTo(rect.right, rect.top + len),
      paint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(rect.left, rect.bottom - len)
        ..lineTo(rect.left, rect.bottom - r)
        ..quadraticBezierTo(rect.left, rect.bottom, rect.left + r, rect.bottom)
        ..lineTo(rect.left + len, rect.bottom),
      paint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(rect.right - len, rect.bottom)
        ..lineTo(rect.right - r, rect.bottom)
        ..quadraticBezierTo(
          rect.right,
          rect.bottom,
          rect.right,
          rect.bottom - r,
        )
        ..lineTo(rect.right, rect.bottom - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CameraBracketsPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _FlowBridgePainter extends CustomPainter {
  final Color color;
  final double progress;

  const _FlowBridgePainter({required this.color, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.28);

    // Subtle dashed horizontal flow track
    const dashWidth = 5.0;
    const dashGap = 5.0;
    double x = 4.0;
    while (x < size.width - 10) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + dashWidth, size.width - 10), y),
        linePaint,
      );
      x += dashWidth + dashGap;
    }

    // Arrowhead at destination
    final arrowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    canvas.drawPath(
      Path()
        ..moveTo(size.width - 11, y - 5)
        ..lineTo(size.width - 5, y)
        ..lineTo(size.width - 11, y + 5),
      arrowPaint,
    );

    // Traveling node pulse along the bridge
    final dotX = 6.0 + (size.width - 18.0) * progress;
    canvas.drawCircle(
      Offset(dotX, y),
      6.5,
      Paint()..color = color.withValues(alpha: 0.18),
    );
    canvas.drawCircle(Offset(dotX, y), 3.4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _FlowBridgePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
