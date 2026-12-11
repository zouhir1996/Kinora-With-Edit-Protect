import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Geometric mark: a screen frame, a gold aperture, and a capture dot.
class KinoraMark extends StatelessWidget {
  const KinoraMark({
    super.key,
    this.size = 88,
    this.onDark = true,
  });

  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _KinoraMarkPainter(onDark: onDark),
    );
  }
}

class _KinoraMarkPainter extends CustomPainter {
  _KinoraMarkPainter({required this.onDark});

  final bool onDark;

  @override
  void paint(Canvas canvas, Size size) {
    final gold = onDark ? AppColors.gold : AppColors.goldDeep;
    final frame = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.08,
        size.height * 0.08,
        size.width * 0.84,
        size.height * 0.84,
      ),
      Radius.circular(size.width * 0.22),
    );
    canvas.drawRRect(
      frame,
      Paint()
        ..color = gold.withValues(alpha: onDark ? 0.16 : 0.12)
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      frame,
      Paint()
        ..color = gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.045,
    );

    final screen = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.24,
        size.height * 0.22,
        size.width * 0.52,
        size.height * 0.40,
      ),
      Radius.circular(size.width * 0.06),
    );
    canvas.drawRRect(
      screen,
      Paint()
        ..color = gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.035,
    );

    final beam = Path()
      ..moveTo(size.width * 0.30, size.height * 0.70)
      ..quadraticBezierTo(
        size.width * 0.52,
        size.height * 0.48,
        size.width * 0.74,
        size.height * 0.62,
      );
    canvas.drawPath(
      beam,
      Paint()
        ..color = gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.04
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(
      Offset(size.width * 0.72, size.height * 0.30),
      size.width * 0.055,
      Paint()..color = AppColors.recordRed,
    );
  }

  @override
  bool shouldRepaint(covariant _KinoraMarkPainter oldDelegate) =>
      oldDelegate.onDark != onDark;
}
