import 'package:flutter/material.dart';

import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/cuan_flow_logo.dart';

/// Translucent scrim with a crisp rounded receipt framing window, corner
/// alignment brackets, and an optional tap-to-focus indicator reticle.
class DocumentGuideOverlay extends StatelessWidget {
  final Offset? focusPoint;
  final bool showFocusRing;
  final String hintText;

  const DocumentGuideOverlay({
    super.key,
    this.focusPoint,
    this.showFocusRing = false,
    this.hintText = 'Posisikan struk di dalam bingkai',
  });

  /// Normalized guide rectangle matching `DocumentCropperService.defaultGuideFraction`.
  static Rect computeGuideRect(Size size) {
    final width = size.width * 0.84;
    final height = (size.height * 0.62).clamp(240.0, size.height - 230.0);
    final left = (size.width - width) / 2;
    final top = (size.height - height) / 2 - 16;
    return Rect.fromLTWH(
      left,
      top.clamp(76.0, size.height - height),
      width,
      height,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final guideRect = computeGuideRect(size);

        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _DocumentGuidePainter(guideRect: guideRect),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              top: guideRect.bottom + 14,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.58),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: CuanFlowColors.mint.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    hintText,
                    textAlign: TextAlign.center,
                    style: AppStyles.caption.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
            if (focusPoint != null && showFocusRing)
              Positioned(
                left: focusPoint!.dx - 32,
                top: focusPoint!.dy - 32,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: showFocusRing ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: Container(
                      key: const Key('camera_focus_indicator'),
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: CuanFlowColors.mint,
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: CuanFlowColors.mint,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _DocumentGuidePainter extends CustomPainter {
  final Rect guideRect;

  const _DocumentGuidePainter({required this.guideRect});

  @override
  void paint(Canvas canvas, Size size) {
    final fullRect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(guideRect, const Radius.circular(20));

    // Dim area outside the receipt guide window
    final overlayPath = Path()
      ..addRect(fullRect)
      ..addRRect(rrect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      overlayPath,
      Paint()..color = Colors.black.withValues(alpha: 0.52),
    );

    // Subtle hairline border around the framing guide
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.35),
    );

    // Crisp Emerald/Mint corner alignment brackets
    final bracketPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..color = CuanFlowColors.mint;

    const len = 26.0;
    const r = 18.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(guideRect.left, guideRect.top + len)
        ..lineTo(guideRect.left, guideRect.top + r)
        ..quadraticBezierTo(
          guideRect.left,
          guideRect.top,
          guideRect.left + r,
          guideRect.top,
        )
        ..lineTo(guideRect.left + len, guideRect.top),
      bracketPaint,
    );

    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(guideRect.right - len, guideRect.top)
        ..lineTo(guideRect.right - r, guideRect.top)
        ..quadraticBezierTo(
          guideRect.right,
          guideRect.top,
          guideRect.right,
          guideRect.top + r,
        )
        ..lineTo(guideRect.right, guideRect.top + len),
      bracketPaint,
    );

    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(guideRect.left, guideRect.bottom - len)
        ..lineTo(guideRect.left, guideRect.bottom - r)
        ..quadraticBezierTo(
          guideRect.left,
          guideRect.bottom,
          guideRect.left + r,
          guideRect.bottom,
        )
        ..lineTo(guideRect.left + len, guideRect.bottom),
      bracketPaint,
    );

    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(guideRect.right - len, guideRect.bottom)
        ..lineTo(guideRect.right - r, guideRect.bottom)
        ..quadraticBezierTo(
          guideRect.right,
          guideRect.bottom,
          guideRect.right,
          guideRect.bottom - r,
        )
        ..lineTo(guideRect.right, guideRect.bottom - len),
      bracketPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _DocumentGuidePainter oldDelegate) {
    return oldDelegate.guideRect != guideRect;
  }
}
