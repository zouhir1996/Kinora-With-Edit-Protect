import 'package:flutter/material.dart';

/// Layout and type tokens for Kinora.
abstract final class AppDesign {
  static const double radiusXs = 8;
  static const double radiusSm = 14;
  static const double radiusMd = 22;
  static const double radiusLg = 28;
  static const double radiusXl = 36;

  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  static const EdgeInsets screenPadding =
      EdgeInsets.symmetric(horizontal: 20);

  static const double bottomNavHeight = 72;
  static const double fabSize = 48;

  static const Duration motionFast = Duration(milliseconds: 180);
  static const Duration motionMedium = Duration(milliseconds: 320);

  static TextStyle sectionLabel(Color color) => TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.6,
        color: color,
      );

  static TextStyle displayTitle(Color color) => TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w600,
        letterSpacing: -1.1,
        height: 1.05,
        color: color,
      );

  static TextStyle subtitle(Color color) => TextStyle(
        fontSize: 14,
        height: 1.4,
        fontWeight: FontWeight.w500,
        color: color,
      );

  static BoxDecoration premiumCard({
    required Color background,
    required Color border,
    Color? shadow,
  }) {
    return BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(radiusMd),
      border: Border.all(color: border),
      boxShadow: [
        BoxShadow(
          color: shadow ?? const Color(0x22000000),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }

  static BoxDecoration accentBarCard({
    required Color background,
    required Color accent,
    Color? border,
  }) {
    return BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(radiusMd),
      border: Border.all(color: border ?? accent.withValues(alpha: 0.28)),
    );
  }

  static BoxDecoration heroCardDecoration({
    required List<Color> gradient,
    double radius = radiusLg,
  }) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradient,
      ),
    );
  }
}
