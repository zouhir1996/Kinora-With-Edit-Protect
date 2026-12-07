import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

enum StudioAnnotationType {
  text,
  arrow,
  rectangle,
  circle,
  highlight,
}

enum StudioTextAlign {
  left,
  center,
  right,
}

/// Normalized overlay (0–1 video space). Timing is absolute within the clip.
class StudioAnnotation {
  StudioAnnotation({
    String? id,
    required this.type,
    required this.start,
    required this.end,
    this.text = 'Text',
    this.fontSizeNorm = 0.045,
    this.color = const Color(0xFFFFFFFF),
    this.outlineColor = const Color(0xFF000000),
    this.outlineWidthNorm = 0.0025,
    this.backgroundColor,
    this.align = StudioTextAlign.center,
    this.fontWeight = FontWeight.w700,
    this.left = 0.2,
    this.top = 0.2,
    this.width = 0.4,
    this.height = 0.12,
    this.x2 = 0.7,
    this.y2 = 0.35,
    this.strokeWidthNorm = 0.008,
  }) : id = id ?? const Uuid().v4();

  final String id;
  final StudioAnnotationType type;
  final Duration start;
  final Duration end;

  final String text;
  final double fontSizeNorm;
  final Color color;
  final Color outlineColor;
  final double outlineWidthNorm;
  final Color? backgroundColor;
  final StudioTextAlign align;
  final FontWeight fontWeight;

  /// Bounding box (text / rect / circle / highlight).
  final double left;
  final double top;
  final double width;
  final double height;

  /// Arrow end point (start is left/top as origin).
  final double x2;
  final double y2;
  final double strokeWidthNorm;

  Duration get duration {
    final ms = end.inMilliseconds - start.inMilliseconds;
    return Duration(milliseconds: ms.clamp(0, 1 << 31));
  }

  bool visibleAt(Duration position) {
    final t = position.inMilliseconds;
    return t >= start.inMilliseconds && t <= end.inMilliseconds;
  }

  StudioAnnotation copyWith({
    StudioAnnotationType? type,
    Duration? start,
    Duration? end,
    String? text,
    double? fontSizeNorm,
    Color? color,
    Color? outlineColor,
    double? outlineWidthNorm,
    Color? backgroundColor,
    bool clearBackground = false,
    StudioTextAlign? align,
    FontWeight? fontWeight,
    double? left,
    double? top,
    double? width,
    double? height,
    double? x2,
    double? y2,
    double? strokeWidthNorm,
  }) {
    return StudioAnnotation(
      id: id,
      type: type ?? this.type,
      start: start ?? this.start,
      end: end ?? this.end,
      text: text ?? this.text,
      fontSizeNorm: fontSizeNorm ?? this.fontSizeNorm,
      color: color ?? this.color,
      outlineColor: outlineColor ?? this.outlineColor,
      outlineWidthNorm: outlineWidthNorm ?? this.outlineWidthNorm,
      backgroundColor:
          clearBackground ? null : (backgroundColor ?? this.backgroundColor),
      align: align ?? this.align,
      fontWeight: fontWeight ?? this.fontWeight,
      left: left ?? this.left,
      top: top ?? this.top,
      width: width ?? this.width,
      height: height ?? this.height,
      x2: x2 ?? this.x2,
      y2: y2 ?? this.y2,
      strokeWidthNorm: strokeWidthNorm ?? this.strokeWidthNorm,
    );
  }

  static StudioAnnotation textDefault(Duration clipDuration) {
    final end = clipDuration > const Duration(seconds: 3)
        ? const Duration(seconds: 3)
        : clipDuration;
    return StudioAnnotation(
      type: StudioAnnotationType.text,
      start: Duration.zero,
      end: end,
      text: 'Your text',
      left: 0.15,
      top: 0.18,
      width: 0.7,
      height: 0.14,
      backgroundColor: const Color(0x99000000),
    );
  }

  static StudioAnnotation shapeDefault(
    StudioAnnotationType type,
    Duration clipDuration,
  ) {
    final end = clipDuration > const Duration(seconds: 3)
        ? const Duration(seconds: 3)
        : clipDuration;
    switch (type) {
      case StudioAnnotationType.arrow:
        return StudioAnnotation(
          type: type,
          start: Duration.zero,
          end: end,
          left: 0.2,
          top: 0.4,
          width: 0.05,
          height: 0.05,
          x2: 0.75,
          y2: 0.55,
          color: const Color(0xFFFC7603),
        );
      case StudioAnnotationType.rectangle:
        return StudioAnnotation(
          type: type,
          start: Duration.zero,
          end: end,
          left: 0.2,
          top: 0.3,
          width: 0.45,
          height: 0.22,
          color: const Color(0xFFFC7603),
        );
      case StudioAnnotationType.circle:
        return StudioAnnotation(
          type: type,
          start: Duration.zero,
          end: end,
          left: 0.3,
          top: 0.3,
          width: 0.35,
          height: 0.2,
          color: const Color(0xFFFC7603),
        );
      case StudioAnnotationType.highlight:
        return StudioAnnotation(
          type: type,
          start: Duration.zero,
          end: end,
          left: 0.15,
          top: 0.45,
          width: 0.7,
          height: 0.1,
          color: const Color(0x66FFEB3B),
        );
      case StudioAnnotationType.text:
        return textDefault(clipDuration);
    }
  }
}
