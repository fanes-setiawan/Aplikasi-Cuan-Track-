import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../constants/app_dimens.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_styles.dart';

/// Refined dark fintech card surface with consistent rounded corners and subtle border.
class FintechCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? color;
  final Gradient? gradient;
  final Color? borderColor;
  final VoidCallback? onTap;

  const FintechCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.radius = AppDimens.radiusCard,
    this.color,
    this.gradient,
    this.borderColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final borderRadius = BorderRadius.circular(radius);
    final decoration = BoxDecoration(
      color: gradient == null ? (color ?? AppColors.surfaceCard) : null,
      gradient: gradient,
      borderRadius: borderRadius,
      border: Border.all(color: borderColor ?? AppColors.hairline, width: 1),
      boxShadow: AppColors.cardShadow,
    );

    if (onTap == null) {
      return Container(
        margin: margin,
        padding: padding ?? const EdgeInsets.all(AppDimens.cardPadding),
        decoration: decoration,
        child: child,
      );
    }

    return Container(
      margin: margin,
      decoration: decoration,
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          splashColor: AppColors.emeraldTint,
          highlightColor: AppColors.hairline,
          child: Padding(
            padding: padding ?? const EdgeInsets.all(AppDimens.cardPadding),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Signature emerald-gradient hero card for Dashboard Balance & primary highlights.
class FintechHeroCard extends StatelessWidget {
  final Widget child;
  final Widget? backgroundOverlay;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final Gradient? gradient;

  const FintechHeroCard({
    super.key,
    required this.child,
    this.backgroundOverlay,
    this.padding,
    this.radius = AppDimens.radiusHero,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: AppColors.heroShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          decoration: BoxDecoration(
            gradient: gradient ?? AppColors.heroBalanceGradient,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: AppColors.isLight
                  ? AppColors.hairlineStrong
                  : AppColors.emeraldBorder,
              width: 1,
            ),
          ),
          child: Stack(
            children: [
              if (backgroundOverlay != null)
                Positioned.fill(child: backgroundOverlay!),
              Padding(
                padding: padding ?? const EdgeInsets.all(AppDimens.s20),
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Consistent section header with optional trailing link (e.g. "Lihat Detail >").
class FintechSectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onActionTap;
  final Widget? trailing;

  const FintechSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onActionTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              if (AppColors.isLight) ...[
                Container(
                  width: 3.5,
                  height: 18,
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryButtonGradient,
                    borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  title,
                  style: AppStyles.cardTitle,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null)
          trailing!
        else if (actionLabel != null && onActionTap != null)
          GestureDetector(
            onTap: onActionTap,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppDimens.xs),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel!,
                    style: AppStyles.caption.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.primary,
                    size: AppDimens.iconS,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Rounded circle or squircle icon badge with translucent semantic backdrop.
class FintechIconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color? backgroundColor;
  final double size;
  final double iconSize;
  final bool isCircle;

  const FintechIconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.backgroundColor,
    this.size = 42,
    this.iconSize = 20,
    this.isCircle = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor ?? color.withValues(alpha: 0.16),
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircle ? null : BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.22), width: 1),
      ),
      child: Icon(icon, color: color, size: iconSize),
    );
  }
}

/// Dashboard quick action shortcut tile (squircle icon + 2-line centered label).
class FintechQuickActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accentColor;
  final VoidCallback onTap;

  const FintechQuickActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLight = AppColors.isLight;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimens.radiusL),
      splashColor: accentColor.withValues(alpha: 0.16),
      child: isLight
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(AppDimens.radiusL),
                border: Border.all(color: AppColors.hairline, width: 1),
                boxShadow: AppColors.cardShadow,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: accentColor, size: 20),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    style: AppStyles.caption.copyWith(
                      color: AppColors.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(AppDimens.radiusL),
                    border: Border.all(color: AppColors.hairline, width: 1),
                  ),
                  child: Center(
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: accentColor, size: 19),
                    ),
                  ),
                ),
                const SizedBox(height: AppDimens.sm),
                Text(
                  label,
                  style: AppStyles.caption.copyWith(
                    color: AppColors.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    height: 1.25,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
    );
  }
}

/// Compact summary metric tile for 3-column financial snapshots (Pemasukan / Pengeluaran / Sisa).
class FintechMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;
  final VoidCallback? onTap;

  const FintechMetricTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return FintechCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.s12,
        vertical: AppDimens.s12,
      ),
      radius: AppDimens.radiusL,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, color: accentColor, size: 18),
          const SizedBox(height: 6),
          Text(
            label,
            style: AppStyles.caption.copyWith(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: AppStyles.figureCompact.copyWith(
                color: AppColors.textPrimary,
              ),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Pill-shaped segmented toggle (e.g. "Pengeluaran" | "Pemasukan").
class FintechSegmentedControl extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const FintechSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDimens.radiusPill),
        border: Border.all(color: AppColors.hairline, width: 1),
      ),
      child: Row(
        children: List.generate(labels.length, (index) {
          final isSelected = index == selectedIndex;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(index),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: AppDimens.durationMenu,
                curve: AppDimens.motionCurve,
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: AppDimens.s12,
                ),
                decoration: BoxDecoration(
                  gradient: isSelected ? AppColors.primaryButtonGradient : null,
                  borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                ),
                child: Text(
                  labels[index],
                  textAlign: TextAlign.center,
                  style: AppStyles.bodyMedium.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isSelected
                        ? AppColors.onPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Rounded pill filter chip for History & Category filtering.
class FintechFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const FintechFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: AppDimens.durationFast,
        curve: AppDimens.motionCurve,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(AppDimens.radiusPill),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.hairline,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: AppStyles.caption.copyWith(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? AppColors.onPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// Consistent dark fintech search field with live clear button.
class FintechSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;

  const FintechSearchBar({
    super.key,
    required this.controller,
    this.hintText = 'Cari transaksi...',
    this.onChanged,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return TextField(
          controller: controller,
          onChanged: onChanged,
          style: AppStyles.bodyText.copyWith(color: AppColors.textPrimary),
          cursorColor: AppColors.primary,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: AppStyles.bodyTextSecondary.copyWith(
              color: AppColors.textMuted,
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              color: AppColors.textMuted,
              size: 20,
            ),
            suffixIcon: value.text.isNotEmpty
                ? IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      color: AppColors.textMuted,
                      size: 18,
                    ),
                    onPressed: () {
                      controller.clear();
                      onChanged?.call('');
                      onClear?.call();
                    },
                  )
                : null,
            filled: true,
            fillColor: AppColors.surfaceElevated,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppDimens.md,
              vertical: AppDimens.s12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppDimens.radiusL),
              borderSide: BorderSide(color: AppColors.hairline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppDimens.radiusL),
              borderSide: BorderSide(color: AppColors.hairline),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppDimens.radiusL),
              borderSide: BorderSide(color: AppColors.primary, width: 1.2),
            ),
          ),
        );
      },
    );
  }
}

/// Smooth animated linear progress bar for Savings Goals & Budget categories.
class FintechProgressBar extends StatelessWidget {
  final double progress;
  final Color? color;
  final Color? trackColor;
  final double height;

  const FintechProgressBar({
    super.key,
    required this.progress,
    this.color,
    this.trackColor,
    this.height = 7,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final clamped = progress.clamp(0.0, 1.0);
    final effectiveColor = color ?? AppColors.primary;
    return SizedBox(
      width: double.infinity,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: trackColor ?? AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(AppDimens.radiusPill),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: AnimatedFractionallySizedBox(
            duration: AppDimens.durationEnter,
            curve: AppDimens.motionCurve,
            widthFactor: clamped,
            heightFactor: 1.0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: effectiveColor,
                borderRadius: BorderRadius.circular(AppDimens.radiusPill),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular ring gauge with rounded stroke caps & centered monospace percentage.
class FintechCircularGauge extends StatelessWidget {
  final double progress;
  final String centerLabel;
  final double size;
  final double strokeWidth;
  final Color? activeColor;
  final Color? trackColor;

  const FintechCircularGauge({
    super.key,
    required this.progress,
    required this.centerLabel,
    this.size = 108,
    this.strokeWidth = 10,
    this.activeColor,
    this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final effectiveActiveColor = activeColor ?? AppColors.primary;
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: progress.clamp(0.0, 1.0)),
        duration: AppDimens.durationEnter,
        curve: AppDimens.motionCurve,
        builder: (context, value, _) {
          return CustomPaint(
            painter: _CircularGaugePainter(
              progress: value,
              strokeWidth: strokeWidth,
              activeColor: effectiveActiveColor,
              trackColor: trackColor ?? AppColors.surfaceElevated,
            ),
            child: Center(
              child: Text(
                centerLabel,
                style: AppStyles.figureLarge.copyWith(
                  fontSize: size * 0.22,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CircularGaugePainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color activeColor;
  final Color trackColor;

  _CircularGaugePainter({
    required this.progress,
    required this.strokeWidth,
    required this.activeColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;

    final sweepAngle = 2 * math.pi * progress;
    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, activePaint);
  }

  @override
  bool shouldRepaint(covariant _CircularGaugePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// Compact semantic pill badge (e.g. "Beta", "+12% dari bulan lalu", "Tercapai").
class FintechStatusBadge extends StatelessWidget {
  final String label;
  final Color? color;
  final Color? backgroundColor;
  final IconData? icon;

  const FintechStatusBadge({
    super.key,
    required this.label,
    this.color,
    this.backgroundColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final effectiveColor = color ?? AppColors.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor ?? effectiveColor.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppDimens.radiusPill),
        border: Border.all(
          color: effectiveColor.withValues(alpha: 0.28),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: effectiveColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppStyles.badgeText.copyWith(color: effectiveColor),
          ),
        ],
      ),
    );
  }
}

/// UI-2.0 borderless quick action bubble — removes framed card clutter while
/// keeping generous tap targets and tactile press-scale feedback.
class FintechActionBubble extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accentColor;
  final VoidCallback onTap;

  const FintechActionBubble({
    super.key,
    required this.icon,
    required this.label,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isLight = AppColors.isLight;
    return AppInteractiveScale(
      onTap: onTap,
      enableHaptics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: isLight
                  ? accentColor.withValues(alpha: 0.12)
                  : accentColor.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Center(child: Icon(icon, color: accentColor, size: 22)),
          ),
          const SizedBox(height: AppDimens.sm),
          Text(
            label,
            style: AppStyles.caption.copyWith(
              color: AppColors.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              height: 1.25,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// UI-2.0 unified open summary strip (replaces 3 separate framed metric cards
/// with one breathable horizontal band separated by quiet vertical hairlines).
class FintechSummaryStrip extends StatelessWidget {
  final List<FintechSummaryItem> items;

  const FintechSummaryStrip({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.sm,
        vertical: AppDimens.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceSection,
        borderRadius: BorderRadius.circular(AppDimens.radiusXL),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (int i = 0; i < items.length; i++) ...[
              Expanded(
                child: AppInteractiveScale(
                  onTap: items[i].onTap,
                  pressedScale: 0.97,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: items[i].accentColor.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            items[i].icon,
                            size: 13,
                            color: items[i].accentColor,
                          ),
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            items[i].label,
                            style: AppStyles.caption.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            items[i].value,
                            style: AppStyles.figureCompact.copyWith(
                              color:
                                  items[i].valueColor ?? AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (i < items.length - 1)
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  indent: 6,
                  endIndent: 6,
                  color: AppColors.hairline,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class FintechSummaryItem {
  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;
  final Color? valueColor;
  final VoidCallback? onTap;

  const FintechSummaryItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
    this.valueColor,
    this.onTap,
  });
}

/// UI-2.0 quiet horizontal hairline divider for open sections and ledger rows.
class FintechHairlineDivider extends StatelessWidget {
  final double indent;
  final double endIndent;

  const FintechHairlineDivider({
    super.key,
    this.indent = 0,
    this.endIndent = 0,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Divider(
      height: 1,
      thickness: 1,
      indent: indent,
      endIndent: endIndent,
      color: AppColors.hairline,
    );
  }
}
