import 'package:flutter/material.dart';

import '../bloc/theme_cubit.dart';

/// Dual-theme fintech design tokens for Cuan Track:
/// 1. `AppThemeMode.rosePinkLight` — Soft Blush & Vibrant Rose/Magenta Light Fintech
/// 2. `AppThemeMode.darkEmerald` — Graphite Dark & Emerald Green Fintech
///
/// All presentation widgets read these getters so toggling themes updates the
/// entire application instantaneously without touching business logic or data.
class AppColors {
  AppColors._();

  static AppThemeMode _mode = AppThemeMode.rosePinkLight;

  static AppThemeMode get themeMode => _mode;
  static bool get isLight => _mode == AppThemeMode.rosePinkLight;
  static bool get isDark => _mode == AppThemeMode.darkEmerald;

  static void setThemeMode(AppThemeMode mode) {
    _mode = mode;
  }

  // Brand Accent
  static Color get primary =>
      isLight ? const Color(0xFFE11D62) : const Color(0xFF10B981);
  static Color get emeraldBright =>
      isLight ? const Color(0xFFFF4D8D) : const Color(0xFF1ED788);
  static Color get emeraldDeep =>
      isLight ? const Color(0xFFBE1251) : const Color(0xFF065F46);
  static Color get emeraldMuted =>
      isLight ? const Color(0xFFFCE7F3) : const Color(0xFF0D3329);
  static Color get emeraldTint =>
      isLight ? const Color(0x1AE11D62) : const Color(0x1F10B981);
  static Color get onPrimary =>
      isLight ? const Color(0xFFFFFFFF) : const Color(0xFF081410);

  static Color get primaryLight {
    final hsl = HSLColor.fromColor(primary);
    return hsl.withLightness((hsl.lightness + 0.12).clamp(0.0, 1.0)).toColor();
  }

  static Color get primaryDark {
    final hsl = HSLColor.fromColor(primary);
    return hsl.withLightness((hsl.lightness - 0.12).clamp(0.0, 1.0)).toColor();
  }

  // Surface Neutral Ramp (UI-2.0 4-level surface hierarchy)
  static Color get surfaceDeep =>
      isLight ? const Color(0xFFFFFFFF) : const Color(0xFF0E0F11);
  static Color get background =>
      isLight ? const Color(0xFFFDF6F9) : const Color(0xFF121315);
  static Color get surface =>
      isLight ? const Color(0xFFFFFFFF) : const Color(0xFF18191C);
  static Color get surfaceCard =>
      isLight ? const Color(0xFFFFFFFF) : const Color(0xFF1B1D21);
  static Color get surfaceSection =>
      isLight ? const Color(0xB8FFFFFF) : const Color(0xB81B1D21);
  static Color get surfaceGlass =>
      isLight ? const Color(0xD9FFFFFF) : const Color(0xCC22252A);
  static Color get surfaceRaised =>
      isLight ? const Color(0xFFF5EBF1) : const Color(0xFF23252A);
  static Color get surfaceElevated =>
      isLight ? const Color(0xFFF8EEF4) : const Color(0xFF25282D);

  // Quiet Borders
  static Color get hairline =>
      isLight ? const Color(0xFFECDAE5) : const Color(0x16EDEDED);
  static Color get hairlineStrong =>
      isLight ? const Color(0xFFF2C2DA) : const Color(0x24EDEDED);
  static Color get emeraldBorder =>
      isLight ? const Color(0x52E11D62) : const Color(0x4010B981);
  static Color get divider => hairline;

  // Text Roles (strict 4-tier contrast hierarchy)
  static Color get textPrimary =>
      isLight ? const Color(0xFF141218) : const Color(0xFFF3F4F6);
  static Color get textSecondary =>
      isLight ? const Color(0xFF52505E) : const Color(0xFFA6A6B0);
  static Color get textMuted =>
      isLight ? const Color(0xFF7C7A8A) : const Color(0xFF7B7B86);
  static Color get textDisabled =>
      isLight ? const Color(0xFFB4B1BF) : const Color(0xFF4D4D56);
  static Color get textHint => textMuted;

  // Hero Balance Card text roles (dark ink on blush hero in Light; white on emerald hero in Dark)
  static Color get heroTextPrimary =>
      isLight ? const Color(0xFF141218) : const Color(0xFFFFFFFF);
  static Color get heroTextSecondary =>
      isLight ? const Color(0xFF52505E) : const Color(0xCCFFFFFF);
  static Color get heroPillBackground =>
      isLight ? const Color(0xE6FFFFFF) : const Color(0x33000000);

  // Semantic Colors (distinct from brand accent for instant financial scanning)
  static Color get positive =>
      isLight ? const Color(0xFF059669) : const Color(0xFF34D399);
  static Color get negative =>
      isLight ? const Color(0xFFDC2626) : const Color(0xFFF87171);
  static Color get warning =>
      isLight ? const Color(0xFFD97706) : const Color(0xFFFBBF24);
  static Color get info =>
      isLight ? const Color(0xFF2563EB) : const Color(0xFF60A5FA);
  static Color get purple =>
      isLight ? const Color(0xFF7C3AED) : const Color(0xFFA78BFA);
  static Color get error => negative;

  // Ambient Canvas & Decorative Shapes (UI-2.0 Living Background)
  static LinearGradient get canvasGradient => isLight
      ? const LinearGradient(
          colors: [Color(0xFFFFEAF3), Color(0xFFFDF6F9), Color(0xFFF8F4FA)],
          stops: [0.0, 0.42, 1.0],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        )
      : const LinearGradient(
          colors: [Color(0xFF101C18), Color(0xFF121315), Color(0xFF0F1012)],
          stops: [0.0, 0.38, 1.0],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        );

  static Color get ambientOrbPrimary =>
      isLight ? const Color(0x38FF4D8D) : const Color(0x2910B981);
  static Color get ambientOrbSecondary =>
      isLight ? const Color(0x29A78BFA) : const Color(0x1F3B82F6);
  static Color get ambientOrbWarm =>
      isLight ? const Color(0x24FDA4AF) : const Color(0x141ED788);

  // Translucent Semantic Fills
  static Color get positiveTint =>
      isLight ? const Color(0x1A10B981) : const Color(0x2434D399);
  static Color get negativeTint =>
      isLight ? const Color(0x1AE11D48) : const Color(0x24EF5350);
  static Color get warningTint =>
      isLight ? const Color(0x1AF97316) : const Color(0x24F59E0B);
  static Color get infoTint =>
      isLight ? const Color(0x1A3B82F6) : const Color(0x243B82F6);
  static Color get purpleTint =>
      isLight ? const Color(0x1A8B5CF6) : const Color(0x248B5CF6);

  // Subtle Elevation Shadows (active in Light theme, flat hairline in Dark)
  static List<BoxShadow> get cardShadow => isLight
      ? const [
          BoxShadow(
            color: Color(0x10E91E63),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ]
      : const [];

  static List<BoxShadow> get heroShadow => isLight
      ? const [
          BoxShadow(
            color: Color(0x24E91E63),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ]
      : const [];

  // Chart Hierarchy
  static List<Color> get chartSeries => isLight
      ? const [
          Color(0xFFE91E63),
          Color(0xFFF472B6),
          Color(0xFF8B5CF6),
          Color(0xFF3B82F6),
          Color(0xFFF97316),
        ]
      : const [
          Color(0xFF10B981),
          Color(0xFF5A5A62),
          Color(0xFF45454C),
          Color(0xFF34343A),
          Color(0xFF28282C),
        ];

  // Multi-series Analytics & Category Palette
  static List<Color> get categoryPalette => isLight
      ? const [
          Color(0xFFE91E63), // Rose Magenta
          Color(0xFF3B82F6), // Blue
          Color(0xFFF97316), // Orange
          Color(0xFF10B981), // Emerald
          Color(0xFF8B5CF6), // Purple
          Color(0xFF06B6D4), // Cyan
          Color(0xFFF43F5E), // Rose
          Color(0xFFEC4899), // Pink
        ]
      : const [
          Color(0xFF3B82F6),
          Color(0xFFF59E0B),
          Color(0xFFEF5350),
          Color(0xFF10B981),
          Color(0xFF8B5CF6),
          Color(0xFF06B6D4),
          Color(0xFFF97316),
          Color(0xFFEC4899),
        ];

  // Card Tonal Gradient
  static LinearGradient get cardTonalGradient => isLight
      ? const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFFFF5F9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        )
      : const LinearGradient(
          colors: [Color(0xFF212327), Color(0xFF19191B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );

  // Hero Balance Card Gradient
  static LinearGradient get heroBalanceGradient => isLight
      ? const LinearGradient(
          colors: [Color(0xFFFFF7FA), Color(0xFFFFE3F0), Color(0xFFFFC2DF)],
          stops: [0.0, 0.55, 1.0],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        )
      : const LinearGradient(
          colors: [Color(0xFF17895A), Color(0xFF0C4F38), Color(0xFF0D2820)],
          stops: [0.0, 0.58, 1.0],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );

  // Primary Pill Button Gradient
  static LinearGradient get primaryButtonGradient => isLight
      ? const LinearGradient(
          colors: [Color(0xFFFF4D8D), Color(0xFFE91E63)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        )
      : const LinearGradient(
          colors: [Color(0xFF20DF8E), Color(0xFF10B981)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        );

  // Accent Banner Gradient (CuanAI greeting & positive highlights)
  static LinearGradient get aiAccentGradient => isLight
      ? const LinearGradient(
          colors: [Color(0xFFFFF0F6), Color(0xFFFFDFEC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        )
      : const LinearGradient(
          colors: [Color(0xFF134836), Color(0xFF0F2620)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );

  // Ambient Radial Glow (Splash / Onboarding / Auth / PinLock)
  static RadialGradient get ambientEmeraldGlow => isLight
      ? const RadialGradient(
          colors: [Color(0x33FF4D8D), Color(0x14FFC2DF), Color(0x00FDF7FA)],
          stops: [0.0, 0.45, 1.0],
          radius: 0.85,
        )
      : const RadialGradient(
          colors: [Color(0x3810B981), Color(0x0D10B981), Color(0x00141415)],
          stops: [0.0, 0.45, 1.0],
          radius: 0.85,
        );

  static Gradient get primaryGradient => cardTonalGradient;
}
