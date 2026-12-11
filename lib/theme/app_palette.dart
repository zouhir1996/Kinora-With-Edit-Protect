import 'package:flutter/material.dart';

import 'app_colors.dart';

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.card,
    required this.elevated,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.peachLight,
    required this.orangeTint,
    required this.indicatorInactive,
    required this.logoBackground,
    required this.divider,
    required this.cardShadow,
    required this.simulatorBannerBg,
    required this.bottomNavBackground,
    required this.headerGradientStart,
    required this.headerGradientEnd,
  });

  final Color background;
  final Color card;
  final Color elevated;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color peachLight;
  final Color orangeTint;
  final Color indicatorInactive;
  final Color logoBackground;
  final Color divider;
  final Color cardShadow;
  final Color simulatorBannerBg;
  final Color bottomNavBackground;
  final Color headerGradientStart;
  final Color headerGradientEnd;

  static const light = AppPalette(
    background: AppColors.vaultBg,
    card: AppColors.vaultSurface,
    elevated: AppColors.vaultElevated,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textMuted: AppColors.textMuted,
    accent: AppColors.goldDeep,
    onAccent: AppColors.onAccent,
    accentSoft: AppColors.peachLight,
    peachLight: AppColors.peachLight,
    orangeTint: Color(0xFFF8F1E4),
    indicatorInactive: Color(0xFFD9D0C3),
    logoBackground: Colors.white,
    divider: Color(0x22000000),
    cardShadow: Color(0x12000000),
    simulatorBannerBg: Color(0xFFF6EBD6),
    bottomNavBackground: Color(0xFFFFFCF7),
    headerGradientStart: Color(0xFFFFFCF7),
    headerGradientEnd: Color(0xFFF4EFE6),
  );

  static const dark = AppPalette(
    background: AppColors.vaultBgDark,
    card: AppColors.vaultSurfaceDark,
    elevated: AppColors.vaultElevatedDark,
    textPrimary: AppColors.textPrimaryDark,
    textSecondary: AppColors.textSecondaryDark,
    textMuted: Color(0xFF8E9AAB),
    accent: AppColors.gold,
    onAccent: AppColors.onAccent,
    accentSoft: Color(0xFF3A3122),
    peachLight: Color(0xFF3A3122),
    orangeTint: AppColors.orangeTint,
    indicatorInactive: AppColors.indicatorInactive,
    logoBackground: AppColors.vaultElevatedDark,
    divider: Color(0x18FFFFFF),
    cardShadow: Color(0x66000000),
    simulatorBannerBg: Color(0xFF2A2418),
    bottomNavBackground: Color(0xFF121A2A),
    headerGradientStart: Color(0xFF121A2A),
    headerGradientEnd: AppColors.ink,
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? card,
    Color? elevated,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? onAccent,
    Color? accentSoft,
    Color? peachLight,
    Color? orangeTint,
    Color? indicatorInactive,
    Color? logoBackground,
    Color? divider,
    Color? cardShadow,
    Color? simulatorBannerBg,
    Color? bottomNavBackground,
    Color? headerGradientStart,
    Color? headerGradientEnd,
  }) {
    return AppPalette(
      background: background ?? this.background,
      card: card ?? this.card,
      elevated: elevated ?? this.elevated,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentSoft: accentSoft ?? this.accentSoft,
      peachLight: peachLight ?? this.peachLight,
      orangeTint: orangeTint ?? this.orangeTint,
      indicatorInactive: indicatorInactive ?? this.indicatorInactive,
      logoBackground: logoBackground ?? this.logoBackground,
      divider: divider ?? this.divider,
      cardShadow: cardShadow ?? this.cardShadow,
      simulatorBannerBg: simulatorBannerBg ?? this.simulatorBannerBg,
      bottomNavBackground: bottomNavBackground ?? this.bottomNavBackground,
      headerGradientStart: headerGradientStart ?? this.headerGradientStart,
      headerGradientEnd: headerGradientEnd ?? this.headerGradientEnd,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      card: Color.lerp(card, other.card, t)!,
      elevated: Color.lerp(elevated, other.elevated, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      peachLight: Color.lerp(peachLight, other.peachLight, t)!,
      orangeTint: Color.lerp(orangeTint, other.orangeTint, t)!,
      indicatorInactive:
          Color.lerp(indicatorInactive, other.indicatorInactive, t)!,
      logoBackground: Color.lerp(logoBackground, other.logoBackground, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      cardShadow: Color.lerp(cardShadow, other.cardShadow, t)!,
      simulatorBannerBg:
          Color.lerp(simulatorBannerBg, other.simulatorBannerBg, t)!,
      bottomNavBackground:
          Color.lerp(bottomNavBackground, other.bottomNavBackground, t)!,
      headerGradientStart:
          Color.lerp(headerGradientStart, other.headerGradientStart, t)!,
      headerGradientEnd:
          Color.lerp(headerGradientEnd, other.headerGradientEnd, t)!,
    );
  }
}
