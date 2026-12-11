import '../../core/identity/product_identity.dart';

class OnboardingPageData {
  const OnboardingPageData({
    required this.kicker,
    required this.title,
    required this.description,
    required this.points,
  });

  final String kicker;
  final String title;
  final String description;
  final List<String> points;
}

const onboardingPages = [
  OnboardingPageData(
    kicker: 'Welcome',
    title: 'A screen studio, not another record button',
    description:
        '${ProductIdentity.name} captures your iPhone, then gives you a place '
        'to finish the clip: trim, merge, annotate, zoom, or cover sensitive text.',
    points: [
      'Full-device capture through Apple’s broadcast control',
      'Real quality profiles applied in the recorder',
      'Clips saved to Photos on this iPhone',
    ],
  ),
  OnboardingPageData(
    kicker: 'Capture',
    title: 'You start it. The system stops it.',
    description:
        'A countdown leads into Apple’s broadcast menu. ${ProductIdentity.name} '
        'cannot silently start or stop a full-device recording. Tap the live REC '
        'banner to flag moments. Stop from the status bar or Control Center, '
        'then come back to import.',
    points: [
      'High, Standard, and Efficient profiles',
      'Tap REC to stamp capture markers',
      'In-app capture only records ${ProductIdentity.name} itself',
    ],
  ),
  OnboardingPageData(
    kicker: 'Library',
    title: 'Keep a working set',
    description:
        'Pin the recordings you are finishing and add a short note. Pins stay '
        'on this iPhone. They do not change the file in Photos.',
    points: [
      'Pinned clips float to the top of Library',
      'Notes are local and private to this device',
      'Search, sort, play, share, or delete as before',
    ],
  ),
  OnboardingPageData(
    kicker: 'Before you share',
    title: 'Edit freely. Review only if you want.',
    description:
        'Studio exports a new video to Photos. Privacy review can look for '
        'emails and phone numbers on-device. It is optional and never locks '
        'your recordings. Advertisements may appear when enabled, but not '
        'during an active recording.',
    points: [
      'Trim, merge, annotate, guided zoom',
      'Optional cover-and-export privacy pass',
      'No account and no upload of your videos',
    ],
  ),
];
