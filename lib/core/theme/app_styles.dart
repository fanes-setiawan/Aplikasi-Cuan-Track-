import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cuan_track/core/utils/app_sizes.dart';
import 'app_colors.dart';

class AppStyles {
  AppStyles._();

  static const List<FontFeature> tabularFeatures = [
    FontFeature.tabularFigures(),
  ];

  static TextStyle get heading1 => GoogleFonts.inter(
    fontSize: AppSizes.font24,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
    height: 1.2,
  );

  static TextStyle get heading2 => GoogleFonts.inter(
    fontSize: AppSizes.font20,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
    height: 1.25,
  );

  static TextStyle get heading3 => GoogleFonts.inter(
    fontSize: AppSizes.font16,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
    height: 1.3,
  );

  static TextStyle get bodyText => GoogleFonts.inter(
    fontSize: AppSizes.font14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 1.45,
  );

  static TextStyle get bodyMedium => GoogleFonts.inter(
    fontSize: AppSizes.font14,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
    height: 1.45,
  );

  static TextStyle get bodyTextSecondary => GoogleFonts.inter(
    fontSize: AppSizes.font14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.45,
  );

  static TextStyle get caption => GoogleFonts.inter(
    fontSize: AppSizes.font12,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 1.35,
  );

  static TextStyle get sectionLabel => GoogleFonts.inter(
    fontSize: AppSizes.font14,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
    height: 1.35,
  );

  static TextStyle get buttonText => GoogleFonts.inter(
    fontSize: AppSizes.font14,
    fontWeight: FontWeight.w600,
    color: AppColors.onPrimary,
    height: 1.2,
  );

  static TextStyle get greetingTitle => GoogleFonts.inter(
    fontSize: AppSizes.font20,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    letterSpacing: -0.3,
    height: 1.25,
  );

  static TextStyle get cardTitle => GoogleFonts.inter(
    fontSize: AppSizes.font16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.3,
  );

  static TextStyle get badgeText => GoogleFonts.inter(
    fontSize: AppSizes.font10,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    letterSpacing: 0.2,
    height: 1.2,
  );

  // Tabular monospace figures for all Rupiah amounts & stats
  static TextStyle get figureHero => GoogleFonts.jetBrainsMono(
    fontSize: 32,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    letterSpacing: -0.8,
    height: 1.1,
    fontFeatures: tabularFeatures,
  );

  static TextStyle get figureDisplay => GoogleFonts.jetBrainsMono(
    fontSize: 30,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
    letterSpacing: -0.6,
    height: 1.1,
    fontFeatures: tabularFeatures,
  );

  static TextStyle get figureLarge => GoogleFonts.jetBrainsMono(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.15,
    fontFeatures: tabularFeatures,
  );

  static TextStyle get figureMedium => GoogleFonts.jetBrainsMono(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
    height: 1.25,
    fontFeatures: tabularFeatures,
  );

  static TextStyle get figureCompact => GoogleFonts.jetBrainsMono(
    fontSize: 13.5,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    letterSpacing: -0.2,
    height: 1.25,
    fontFeatures: tabularFeatures,
  );

  static TextStyle get figureSmall => GoogleFonts.jetBrainsMono(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.3,
    fontFeatures: tabularFeatures,
  );

  static TextStyle get percentMono => GoogleFonts.jetBrainsMono(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.2,
    fontFeatures: tabularFeatures,
  );

  static TextStyle get metaMono => GoogleFonts.jetBrainsMono(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 1.35,
    fontFeatures: tabularFeatures,
  );
}
