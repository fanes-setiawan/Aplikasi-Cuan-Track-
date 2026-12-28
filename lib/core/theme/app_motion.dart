import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';

/// UI-2.0 standardized motion choreography for Cuan Track.
/// Subtle, responsive transitions without sluggish or distracting animations.
class AppMotion {
  AppMotion._();

  static const Curve curveStandard = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve curveExit = Cubic(0.4, 0.0, 1.0, 1.0);

  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration page = Duration(milliseconds: 300);
  static const Duration sheet = Duration(milliseconds: 320);

  /// Smooth fade + subtle slide route transition replacing abrupt default jumps.
  static Route<T> route<T>(
    Widget page, {
    Offset beginOffset = const Offset(0.0, 0.04),
    RouteSettings? settings,
  }) {
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: AppMotion.page,
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: curveStandard,
          reverseCurve: curveExit,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: beginOffset,
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  /// Standardized modal bottom sheet with rounded top corners and smooth motion.
  static Future<T?> showModalSheet<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool isScrollControlled = true,
    bool useSafeArea = true,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      useSafeArea: useSafeArea,
      backgroundColor: AppColors.surfaceCard,
      barrierColor: Colors.black.withValues(
        alpha: AppColors.isLight ? 0.36 : 0.6,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: builder,
    );
  }
}

/// Keeps all tab subtrees alive like [IndexedStack] while adding a subtle
/// cross-fade and micro-slide when switching tabs.
class AppAnimatedTabView extends StatelessWidget {
  final int currentIndex;
  final List<Widget> children;

  const AppAnimatedTabView({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: List.generate(children.length, (index) {
        final bool isActive = index == currentIndex;
        return IgnorePointer(
          ignoring: !isActive,
          child: AnimatedOpacity(
            opacity: isActive ? 1.0 : 0.0,
            duration: AppMotion.normal,
            curve: AppMotion.curveStandard,
            child: AnimatedSlide(
              offset: isActive ? Offset.zero : const Offset(0.0, 0.014),
              duration: AppMotion.normal,
              curve: AppMotion.curveStandard,
              child: TickerMode(enabled: isActive, child: children[index]),
            ),
          ),
        );
      }),
    );
  }
}

/// Tactile press-scale micro-interaction wrapper for buttons, action bubbles, and rows.
class AppInteractiveScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final bool enableHaptics;
  final BorderRadius? borderRadius;

  const AppInteractiveScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.96,
    this.enableHaptics = false,
    this.borderRadius,
  });

  @override
  State<AppInteractiveScale> createState() => _AppInteractiveScaleState();
}

class _AppInteractiveScaleState extends State<AppInteractiveScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => _setPressed(true),
      onTapUp: widget.onTap == null ? null : (_) => _setPressed(false),
      onTapCancel: widget.onTap == null ? null : () => _setPressed(false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.enableHaptics) {
                HapticFeedback.selectionClick();
              }
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: AppMotion.fast,
        curve: AppMotion.curveStandard,
        child: widget.child,
      ),
    );
  }
}

/// Smooth content switcher for dynamic numbers, privacy toggles, and states.
class AppValueSwitcher extends StatelessWidget {
  final Widget child;
  final Duration duration;

  const AppValueSwitcher({
    super.key,
    required this.child,
    this.duration = AppMotion.fast,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: AppMotion.curveStandard,
      switchOutCurve: AppMotion.curveExit,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
