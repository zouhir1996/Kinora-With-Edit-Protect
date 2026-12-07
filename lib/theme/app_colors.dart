import 'package:flutter/material.dart';

/// Premium dark studio palette — XRecorder - Screen Recorder.
abstract final class AppColors {
  // Core brand (orange from app icon: yellow → orange → vermilion)
  static const Color primaryOrange = Color(0xFFFC7603);
  static const Color deepOrange = Color(0xFFD70F02);
  static const Color splashOrange = Color(0xFFD70F02);
  static const Color primaryOrangeLight = Color(0xFFFCB650);
  static const Color softOrange = Color(0xFFFFD0A8);

  // Dark surfaces (primary product look)
  static const Color vaultBgDark = Color(0xFF101114);
  static const Color vaultSurfaceDark = Color(0xFF1C1E23);
  static const Color vaultElevatedDark = Color(0xFF262A33);

  // Light surfaces (optional appearance)
  static const Color vaultBg = Color(0xFFF4F5F7);
  static const Color vaultSurface = Color(0xFFFFFFFF);
  static const Color vaultElevated = Color(0xFFEEEFF2);

  static const Color textPrimary = Color(0xFF12141A);
  static const Color textPrimaryDark = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF6B7080);
  static const Color textSecondaryDark = Color(0xFFA5A8B2);
  static const Color textMuted = Color(0xFF8B90A0);

  static const Color peachLight = Color(0xFFFFE8D6);
  static const Color orangeTint = Color(0xFF1F1008);

  // Privacy (distinct but on-brand)
  static const Color privacyNavy = Color(0xFF12141A);
  static const Color privacySurface = Color(0xFF1C1E23);
  static const Color privacyTeal = primaryOrange;
  static const Color privacyTealDark = deepOrange;

  static const Color linkBlue = Color(0xFF5AC8FA);
  static const Color greenAccent = Color(0xFF34C759);
  static const Color recordRed = Color(0xFFFF3B30);
  static const Color recordRedGlow = Color(0xFFFC8400);

  static const Color indicatorInactive = Color(0xFF3A3E48);
}
