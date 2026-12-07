import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import '../../theme/app_colors.dart';

class OnboardingPageData {
  const OnboardingPageData({
    required this.title,
    required this.description,
    required this.features,
    required this.icon,
    required this.colors,
    required this.accentColor,
  });

  final String title;
  final String description;
  final List<String> features;
  final IconData icon;
  final List<Color> colors;
  final Color accentColor;
}

const onboardingPages = [
  OnboardingPageData(
    title: 'Professional screen recording',
    description:
        '${AppConfig.appDisplayName} captures your iPhone screen with real '
        'quality presets — High, Standard, and Efficient — applied in the '
        'recording pipeline.',
    features: [
      'Reliable ReplayKit broadcast capture',
      'Real bitrate & resolution profiles',
      'Countdown before Apple’s recorder',
    ],
    icon: Icons.fiber_manual_record,
    colors: [Color(0xFFFCB650), Color(0xFFD70F02)],
    accentColor: AppColors.primaryOrange,
  ),
  OnboardingPageData(
    title: 'Video Studio after you record',
    description:
        'Trim, merge, annotate, guided zoom, and social export presets are '
        'ready in Video Studio — then use optional privacy review before you share.',
    features: [
      'Trim, merge, annotate & guided zoom',
      'Social export aspect presets',
      'Clip library & session summary',
    ],
    icon: Icons.movie_filter_outlined,
    colors: [Color(0xFFFFB86B), Color(0xFFFC7603)],
    accentColor: AppColors.primaryOrangeLight,
  ),
  OnboardingPageData(
    title: 'Privacy when you need it',
    description:
        'Scan for emails and phone numbers, cover sensitive spots, and export a '
        'safer copy — powerful, but never mandatory to access your recordings.',
    features: [
      'Privacy Score & OCR scan',
      'Cover regions & safe export',
      'Share with an optional check',
    ],
    icon: Icons.security_rounded,
    colors: [Color(0xFFFFD0A8), Color(0xFFC41E02)],
    accentColor: AppColors.splashOrange,
  ),
];
