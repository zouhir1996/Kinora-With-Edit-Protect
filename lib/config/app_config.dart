import '../core/identity/product_identity.dart';
import '../core/platform/platform_ids.dart';

/// Stable facade used across screens.
abstract final class AppConfig {
  static const String appDisplayName = ProductIdentity.displayName;
  static const String appName = ProductIdentity.name;
  static const String splashName = ProductIdentity.name;
  static const String splashSubtitle = ProductIdentity.splashSubtitle;
  static const String appTagline = ProductIdentity.tagline;
  static const String appStoreSubtitle = ProductIdentity.storeSubtitle;

  static const String packageName = PlatformIds.appBundleId;
  static const String broadcastExtensionBundleId =
      PlatformIds.broadcastExtensionBundleId;
  static const String broadcastSetupUiBundleId =
      PlatformIds.broadcastSetupUiBundleId;
  static const String appGroupId = PlatformIds.appGroupId;

  static const String privacyPolicyUrl = ProductIdentity.privacyPolicyUrl;
  static const String supportUrl = ProductIdentity.supportUrl;
  static const String supportEmail = ProductIdentity.supportEmail;

  static String get supportEmailUrl => 'mailto:$supportEmail';

  static const String? appStoreId = ProductIdentity.appStoreId;

  static bool get showRateApp => appStoreId != null && appStoreId!.isNotEmpty;

  static String? get appStoreReviewUrl => showRateApp
      ? 'https://apps.apple.com/app/id$appStoreId?action=write-review'
      : null;

  static const String appVersion = ProductIdentity.version;
}
