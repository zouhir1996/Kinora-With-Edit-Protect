import 'package:flutter/material.dart';

/// Kinora color tokens. Gold on ink, not the previous orange studio.
abstract final class AppColors {
  static const Color gold = Color(0xFFE4C27A);
  static const Color goldDeep = Color(0xFF8C6428);
  static const Color goldSoft = Color(0xFFF3E2C0);
  static const Color ink = Color(0xFF0E1726);
  static const Color inkRaised = Color(0xFF172235);
  static const Color inkElevated = Color(0xFF243044);

  /// Brand fills. Dark gold reads on both light paper and as a chip fill.
  static const Color primaryOrange = gold;
  static const Color deepOrange = Color(0xFF6E5424);
  static const Color splashOrange = ink;
  static const Color primaryOrangeLight = Color(0xFFF0D7A4);
  static const Color softOrange = goldSoft;

  static const Color vaultBgDark = ink;
  static const Color vaultSurfaceDark = inkRaised;
  static const Color vaultElevatedDark = inkElevated;

  static const Color vaultBg = Color(0xFFF4EFE6);
  static const Color vaultSurface = Color(0xFFFFFCF7);
  static const Color vaultElevated = Color(0xFFF6EFE3);

  static const Color textPrimary = Color(0xFF1A1714);
  static const Color textPrimaryDark = Color(0xFFF7F1E6);
  static const Color textSecondary = Color(0xFF6E675C);
  static const Color textSecondaryDark = Color(0xFFB7C0CE);
  static const Color textMuted = Color(0xFF8E877C);

  static const Color peachLight = Color(0xFFF6EBD6);
  static const Color orangeTint = Color(0xFF241C12);

  static const Color privacyNavy = ink;
  static const Color privacySurface = inkRaised;
  static const Color privacyTeal = gold;
  static const Color privacyTealDark = goldDeep;

  static const Color linkBlue = Color(0xFF8FB4C9);
  static const Color greenAccent = Color(0xFF3E9B74);
  static const Color recordRed = Color(0xFFE23D3D);
  static const Color recordRedGlow = Color(0xFFB42323);

  static const Color indicatorInactive = Color(0xFF3C4A60);
  static const Color onAccent = Color(0xFF1C1408);
}
