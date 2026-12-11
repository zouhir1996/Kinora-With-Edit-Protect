/// Signing and container identifiers for Kinora.
///
/// [ActivePlatformIds] are what the current Xcode project, entitlements, and
/// provisioning profiles use. Changing them without new App IDs, an App Group,
/// and profiles will break ReplayKit and signing.
///
/// [TargetPlatformIds] are the independent product identifiers. Wire them in
/// Apple Developer + Xcode only after the checklist in
/// `docs/independent_app_identifiers.md` is complete.
abstract final class ActivePlatformIds {
  static const String appBundleId = 'com.kinora.screenrecorder.redact';
  static const String broadcastExtensionBundleId =
      'com.kinora.screenrecorder.redact.BroadcastExtension';
  static const String broadcastSetupUiBundleId =
      'com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI';
  static const String appGroupId =
      'group.com.kinora.screenrecorder.redact.capture';

  /// Flutter ↔ native method channels currently registered in SceneDelegate.
  static const String replayKitChannel = 'azrecorder/replaykit';
  static const String photosChannel = 'azrecorder/photos';
}

/// Destination identifiers for a fully independent Kinora App Store listing.
abstract final class TargetPlatformIds {
  static const String appBundleId = 'com.kinora.studio';
  static const String broadcastExtensionBundleId =
      'com.kinora.studio.BroadcastExtension';
  static const String broadcastSetupUiBundleId =
      'com.kinora.studio.BroadcastSetupUI';
  static const String appGroupId = 'group.com.kinora.studio.shared';

  static const String replayKitChannel = 'kinora/replaykit';
  static const String photosChannel = 'kinora/photos';
}

/// Runtime facade — always [ActivePlatformIds] until the cutover is approved.
abstract final class PlatformIds {
  static const String appBundleId = ActivePlatformIds.appBundleId;
  static const String broadcastExtensionBundleId =
      ActivePlatformIds.broadcastExtensionBundleId;
  static const String broadcastSetupUiBundleId =
      ActivePlatformIds.broadcastSetupUiBundleId;
  static const String appGroupId = ActivePlatformIds.appGroupId;
  static const String replayKitChannel = ActivePlatformIds.replayKitChannel;
  static const String photosChannel = ActivePlatformIds.photosChannel;

  static const bool usingIndependentIds =
      appBundleId == TargetPlatformIds.appBundleId;
}
