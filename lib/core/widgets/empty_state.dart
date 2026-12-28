import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../constants/app_dimens.dart';

class EmptyState extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? assetPath;
  final VoidCallback? onAction;
  final String? actionLabel;
  final double? imageWidth;
  final EdgeInsetsGeometry? padding;
  final Widget? customAnimation;

  const EmptyState({
    super.key,
    required this.title,
    this.subtitle,
    this.assetPath,
    this.onAction,
    this.actionLabel,
    this.imageWidth,
    this.padding,
    this.customAnimation,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding:
            padding ??
            const EdgeInsets.symmetric(
              horizontal: AppDimens.lg,
              vertical: AppDimens.xl,
            ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (customAnimation != null)
              customAnimation!
            else if (assetPath != null)
              SvgPicture.asset(assetPath!, width: imageWidth ?? 96)
            else
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.surfaceRaised,
                  borderRadius: BorderRadius.circular(AppDimens.radiusM),
                  border: Border.all(color: AppColors.hairline),
                ),
                child: Icon(
                  Icons.receipt_long_outlined,
                  color: AppColors.textMuted,
                  size: 20,
                ),
              ),
            const SizedBox(height: AppDimens.md),
            Text(
              title,
              style: AppStyles.heading3.copyWith(color: AppColors.textPrimary),
              textAlign: TextAlign.center,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppDimens.sm),
              Text(
                subtitle!,
                style: AppStyles.bodyTextSecondary,
                textAlign: TextAlign.center,
              ),
            ],
            if (onAction != null && actionLabel != null) ...[
              const SizedBox(height: AppDimens.lg),
              ElevatedButton(
                onPressed: onAction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  minimumSize: const Size(180, AppDimens.buttonHeightM),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimens.lg,
                    vertical: AppDimens.s12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppDimens.radiusM),
                  ),
                  elevation: 0,
                ),
                child: Text(actionLabel!, style: AppStyles.buttonText),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
