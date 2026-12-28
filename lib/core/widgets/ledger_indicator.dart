import 'package:flutter/material.dart';
import '../constants/app_dimens.dart';
import '../theme/app_colors.dart';

/// Signature Cuan Track detail: a crisp 2px vertical ledger indicator bar
/// paired consistently with monetary rows (transactions, budgets, savings, debts).
enum _LedgerRole { custom, income, expense, accent, neutral }

class LedgerIndicator extends StatelessWidget {
  final Color? color;
  final double height;
  final _LedgerRole _role;

  const LedgerIndicator({
    super.key,
    required Color this.color,
    this.height = 32,
  }) : _role = _LedgerRole.custom;

  const LedgerIndicator.income({super.key, this.height = 32})
    : color = null,
      _role = _LedgerRole.income;

  const LedgerIndicator.expense({super.key, this.height = 32})
    : color = null,
      _role = _LedgerRole.expense;

  const LedgerIndicator.accent({super.key, this.height = 32})
    : color = null,
      _role = _LedgerRole.accent;

  const LedgerIndicator.neutral({super.key, this.height = 32})
    : color = null,
      _role = _LedgerRole.neutral;

  Color _resolveColor() {
    switch (_role) {
      case _LedgerRole.custom:
        return color ?? AppColors.primary;
      case _LedgerRole.income:
        return AppColors.positive;
      case _LedgerRole.expense:
        return AppColors.negative;
      case _LedgerRole.accent:
        return AppColors.primary;
      case _LedgerRole.neutral:
        return AppColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Container(
      width: 2,
      height: height,
      decoration: BoxDecoration(
        color: _resolveColor(),
        borderRadius: BorderRadius.circular(1),
      ),
    );
  }
}

/// Standard Graphite surface card with a 1px hairline border and no glow.
class LedgerCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? color;
  final Gradient? gradient;
  final VoidCallback? onTap;

  const LedgerCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.radius = AppDimens.radiusL,
    this.color,
    this.gradient,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      color: gradient == null ? (color ?? AppColors.surface) : null,
      gradient: gradient,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppColors.hairline, width: 1),
    );

    final content = Container(
      margin: margin,
      padding: padding ?? const EdgeInsets.all(AppDimens.md),
      decoration: decoration,
      child: child,
    );

    if (onTap == null) return content;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: content,
    );
  }
}
