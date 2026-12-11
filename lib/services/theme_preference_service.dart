import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/storage/preference_keys.dart';

enum AppThemePreference { light, dark, system }

abstract final class ThemePreferenceService {
  static ThemeMode toThemeMode(AppThemePreference preference) {
    return switch (preference) {
      AppThemePreference.light => ThemeMode.light,
      AppThemePreference.dark => ThemeMode.dark,
      AppThemePreference.system => ThemeMode.system,
    };
  }

  static AppThemePreference fromThemeMode(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.dark => AppThemePreference.dark,
      ThemeMode.system => AppThemePreference.system,
      ThemeMode.light => AppThemePreference.light,
    };
  }

  static Future<AppThemePreference> load() async {
    final prefs = await SharedPreferences.getInstance();
    await PreferenceKeys.migrateIfNeeded(prefs);
    final value = prefs.getString(PreferenceKeys.themeMode);
    return switch (value) {
      'dark' => AppThemePreference.dark,
      'system' => AppThemePreference.system,
      'light' => AppThemePreference.light,
      _ => AppThemePreference.dark,
    };
  }

  static Future<void> save(AppThemePreference preference) async {
    final prefs = await SharedPreferences.getInstance();
    await PreferenceKeys.migrateIfNeeded(prefs);
    await prefs.setString(PreferenceKeys.themeMode, preference.name);
  }
}
