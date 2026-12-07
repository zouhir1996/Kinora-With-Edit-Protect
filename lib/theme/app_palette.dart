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

  /// Optional light appearance — still studio-aligned.
  static const light = AppPalette(
    background: AppColors.vaultBg,
    card: AppColors.vaultSurface,
    elevated: AppColors.vaultElevated,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textMuted: AppColors.textMuted,
    accent: AppColors.primaryOrange,
    accentSoft: AppColors.peachLight,
    peachLight: AppColors.peachLight,
    orangeTint: Color(0xFFFFF3E8),
    indicatorInactive: Color(0xFFD0D3DC),
    logoBackground: Colors.white,
    divider: Color(0x22000000),
    cardShadow: Color(0x14000000),
    simulatorBannerBg: Color(0xFFFFE8D6),
    bottomNavBackground: Color(0xFFFFFFFF),
    headerGradientStart: AppColors.primaryOrange,
    headerGradientEnd: AppColors.deepOrange,
  );

  /// Primary product look — premium dark studio.
  static const dark = AppPalette(
    background: AppColors.vaultBgDark,
    card: AppColors.vaultSurfaceDark,
    elevated: AppColors.vaultElevatedDark,
    textPrimary: AppColors.textPrimaryDark,
    textSecondary: AppColors.textSecondaryDark,
    textMuted: AppColors.textSecondaryDark,
    accent: AppColors.primaryOrange,
    accentSoft: Color(0xFF3D2410),
    peachLight: Color(0xFF3D2410),
    orangeTint: AppColors.orangeTint,
    indicatorInactive: AppColors.indicatorInactive,
    logoBackground: AppColors.vaultElevatedDark,
    divider: Color(0x22FFFFFF),
    cardShadow: Color(0x66000000),
    simulatorBannerBg: Color(0xFF1F1008),
    bottomNavBackground: Color(0xFF14161A),
    headerGradientStart: Color(0xFF1C1E23),
    headerGradientEnd: Color(0xFF16181D),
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
