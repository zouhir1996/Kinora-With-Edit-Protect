/// Facts about data practices vs shipped SDK behavior.
///
/// Keep App Store Connect "App Privacy" aligned with
/// `ios/Runner/PrivacyInfo.xcprivacy` and this file.
abstract final class PrivacyAudit {
  static const tracksUsers = false;
  static const hasAttPrompt = false;
  static const facebookAudienceNetworkAllowed = false;
  static const admobNonPersonalizedAds = true;
  static const facebookAdvertiserTrackingEnabled = false;
  static const adsSuppressedWhileRecording = true;
  static const videosUploadedByKinora = false;
  static const accountRequired = false;

  static const advertisingPartnersWhenEnabled = <String>[
    'Google AdMob',
    'AppLovin',
    'ironSource / LevelPlay',
  ];

  static const collectedWhenAdsEnabled = <String>[
    'Device ID',
    'Advertising data',
    'Product interaction',
    'Coarse location',
    'Diagnostics (crash / performance)',
  ];

  static const summary = '''
Kinora does not prompt for App Tracking Transparency and sets
NSPrivacyTracking to false. Facebook Audience Network is stripped from the
remote ads config before init because its privacy manifest declares tracking.
AdMob requests use nonPersonalizedAds. Ads are never presented while a
recording is active. Recordings are not uploaded by Kinora.
''';
}
