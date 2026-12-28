import 'package:flutter/material.dart';

class AppDimens {
  AppDimens._();

  // Strict 4px spacing scale
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double s12 = 12.0;
  static const double md = 16.0;
  static const double s20 = 20.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double xxl = 40.0;
  static const double cardPadding = md;
  static const double screenHorizontal = s20;

  // Radius scale (consistent rounded fintech cards & pills)
  static const double radiusXS = 4.0;
  static const double radiusS = 6.0;
  static const double radiusM = 12.0;
  static const double radiusL = 16.0;
  static const double radiusCard = 18.0;
  static const double radiusXL = 20.0;
  static const double radiusHero = 22.0;
  static const double round = 100.0;
  static const double radiusPill = 999.0;

  // Uniform icon sizes
  static const double iconS = 16.0;
  static const double iconM = 18.0;
  static const double iconL = 24.0;
  static const double iconXL = 32.0;

  // Control heights (4px multiples)
  static const double buttonHeightS = 36.0;
  static const double buttonHeightM = 48.0;
  static const double buttonHeightL = 52.0;
  static const double rowHeight = 44.0;

  // Single easing curve & consistent motion durations
  static const Curve motionCurve = Cubic(0.22, 1, 0.36, 1);
  static const Duration durationFast = Duration(milliseconds: 150);
  static const Duration durationMenu = Duration(milliseconds: 200);
  static const Duration durationEnter = Duration(milliseconds: 300);
}
