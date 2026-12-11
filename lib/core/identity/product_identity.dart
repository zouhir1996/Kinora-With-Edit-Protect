import '../platform/platform_ids.dart';

/// Public identity for Kinora With Edit & Protect.
///
/// Bundle IDs and App Group resolve through [PlatformIds] (Active signing
/// profile). Target independent IDs live beside them for cutover.
abstract final class ProductIdentity {
  static const String name = 'Kinora With Edit & Protect';
  static const String displayName = 'Kinora With Edit & Protect';
  static const String storeName = 'Kinora With Edit & Protect';
  static const String shortName = 'Kinora';
  static const String tagline = 'Capture. Edit. Protect.';
  static const String splashSubtitle = 'Screen studio for iPhone';
  static const String storeSubtitle = 'Record, edit & protect';

  static const String version = '2.1.0';

  static const String packageName = PlatformIds.appBundleId;
  static const String broadcastExtensionBundleId =
      PlatformIds.broadcastExtensionBundleId;
  static const String broadcastSetupUiBundleId =
      PlatformIds.broadcastSetupUiBundleId;
  static const String appGroupId = PlatformIds.appGroupId;

  static const String privacyPolicyUrl =
      'https://sites.google.com/view/privacy--az-recorder-/home';
  static const String supportUrl =
      'https://sites.google.com/view/sup-az-recorder-screen/home';
  static const String supportEmail = 'moufarijamix50@gmail.com';

  static const String? appStoreId = null;
}

/// User-facing copy that has to match what the app actually does.
abstract final class ProductCopy {
  static const String privacySummary =
      '${ProductIdentity.displayName} is a screen studio for iPhone. It records '
      'the screen, saves clips to Photos, and can trim, merge, annotate, zoom, '
      'and cover sensitive text before you share.\n\n'
      'Recordings are not uploaded to our servers. There is no account. '
      'Photos access is used to read, save, and delete clips you choose. '
      'Microphone access is optional and only used when you record with audio. '
      'The camera is not used; iOS still shows a camera note because media '
      'libraries referenced by recording and export mention camera APIs.\n\n'
      'The app may show advertisements (on launch, between sections, and before '
      'some actions). When a remote configuration enables them, advertising '
      'partners such as Google AdMob, AppLovin, and ironSource can receive '
      'device identifiers, advertising data, coarse location, and diagnostics '
      'for advertising and analytics. Meta Audience Network is not used. '
      'The app does not use App Tracking Transparency. Ads are not shown while '
      'a recording is in progress.\n\n'
      'Privacy review runs on this iPhone: it can sample frames, look for '
      'emails and phone numbers, and export a covered copy. It never blocks '
      'access to your recordings.\n\n'
      'The full policy is on the website linked below.';

  static const String settingsFooter =
      '${ProductIdentity.displayName} keeps capture, editing, and optional '
      'protection in one studio. Clips stay in Photos unless you share them. '
      'English interface.';
}
