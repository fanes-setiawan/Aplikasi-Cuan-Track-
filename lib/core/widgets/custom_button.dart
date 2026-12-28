import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../constants/app_dimens.dart';

class CustomButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;
  final bool isOutlined;
  final Widget? icon;
  final Color? backgroundColor;
  final Color? textColor;
  final Gradient? gradient;
  final bool usePill;
  final double? height;

  const CustomButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isOutlined = false,
    this.icon,
    this.backgroundColor,
    this.textColor,
    this.gradient,
    this.usePill = false,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isOutlined
        ? (backgroundColor ?? AppColors.surfaceRaised)
        : (backgroundColor ?? AppColors.primary);
    final fg =
        textColor ?? (isOutlined ? AppColors.textPrimary : AppColors.onPrimary);
    final radius = usePill ? AppDimens.radiusPill : AppDimens.radiusM;
    final resolvedHeight = height ?? AppDimens.buttonHeightM;

    if (!isOutlined && gradient != null) {
      return SizedBox(
        width: double.infinity,
        height: resolvedHeight,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(radius),
          ),
          child: ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: fg,
              padding: const EdgeInsets.symmetric(horizontal: AppDimens.s20),
              elevation: 0,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius),
              ),
            ),
            child: _buildContent(fg),
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: resolvedHeight,
      child: isOutlined
          ? OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                backgroundColor: bg,
                foregroundColor: fg,
                side: BorderSide(color: AppColors.hairline, width: 1),
                padding: const EdgeInsets.symmetric(horizontal: AppDimens.s20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(radius),
                ),
                elevation: 0,
              ),
              child: _buildContent(fg),
            )
          : ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: bg,
                foregroundColor: fg,
                padding: const EdgeInsets.symmetric(horizontal: AppDimens.s20),
                elevation: 0,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(radius),
                ),
              ),
              child: _buildContent(fg),
            ),
    );
  }

  Widget _buildContent(Color resolvedTextColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[icon!, const SizedBox(width: AppDimens.sm)],
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppStyles.buttonText.copyWith(color: resolvedTextColor),
          ),
        ),
      ],
    );
  }
}
