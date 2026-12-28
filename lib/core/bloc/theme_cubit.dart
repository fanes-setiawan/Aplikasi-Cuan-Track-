import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_colors.dart';

/// Supported visual themes for Cuan Track.
/// Only affects Presentation Layer colors/styling; zero impact on data or logic.
enum AppThemeMode { rosePinkLight, darkEmerald }

class ThemeCubit extends Cubit<AppThemeMode> {
  static const String _prefsKey = 'app_theme_mode';

  ThemeCubit({AppThemeMode initialMode = AppThemeMode.rosePinkLight})
    : super(initialMode) {
    AppColors.setThemeMode(initialMode);
    _applySystemUiStyle(initialMode);
  }

  /// Safely looks up [ThemeCubit] if present in the widget tree.
  static ThemeCubit? maybeOf(BuildContext context, {bool listen = true}) {
    try {
      return BlocProvider.of<ThemeCubit>(context, listen: listen);
    } catch (_) {
      return null;
    }
  }

  /// Reads saved theme preference before `runApp` to prevent initial theme flash.
  static Future<AppThemeMode> loadSavedThemeMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved == AppThemeMode.darkEmerald.name) {
        AppColors.setThemeMode(AppThemeMode.darkEmerald);
        return AppThemeMode.darkEmerald;
      }
      if (saved == AppThemeMode.rosePinkLight.name) {
        AppColors.setThemeMode(AppThemeMode.rosePinkLight);
        return AppThemeMode.rosePinkLight;
      }
    } catch (_) {
      // Fallback safely to default Rose Pink Light mode.
    }
    AppColors.setThemeMode(AppThemeMode.rosePinkLight);
    return AppThemeMode.rosePinkLight;
  }

  Future<void> setTheme(AppThemeMode mode) async {
    AppColors.setThemeMode(mode);
    _applySystemUiStyle(mode);
    emit(mode);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, mode.name);
    } catch (_) {
      // Keep in-memory theme applied even if SharedPreferences fails transiently.
    }
  }

  Future<void> toggleTheme() async {
    final next = state == AppThemeMode.rosePinkLight
        ? AppThemeMode.darkEmerald
        : AppThemeMode.rosePinkLight;
    await setTheme(next);
  }

  static void _applySystemUiStyle(AppThemeMode mode) {
    final isLight = mode == AppThemeMode.rosePinkLight;
    SystemChrome.setSystemUIOverlayStyle(
      (isLight ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light)
          .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: AppColors.surfaceDeep,
            systemNavigationBarIconBrightness: isLight
                ? Brightness.dark
                : Brightness.light,
          ),
    );
  }
}
