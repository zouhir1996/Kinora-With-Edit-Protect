import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sh_rec/core/platform/platform_ids.dart';
import 'package:sh_rec/core/privacy/privacy_audit.dart';
import 'package:sh_rec/core/storage/preference_keys.dart';
import 'package:sh_rec/features/capture/domain/capture_markers.dart';
import 'package:sh_rec/features/library/domain/library_filters.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('active signing ids stay on the current App Store profile', () {
    expect(PlatformIds.appBundleId, ActivePlatformIds.appBundleId);
    expect(PlatformIds.appGroupId, ActivePlatformIds.appGroupId);
    expect(PlatformIds.usingIndependentIds, isFalse);
    expect(TargetPlatformIds.appBundleId, 'com.kinora.studio');
    expect(TargetPlatformIds.appGroupId, 'group.com.kinora.studio.shared');
  });

  test('privacy audit matches no-tracking product rules', () {
    expect(PrivacyAudit.tracksUsers, isFalse);
    expect(PrivacyAudit.hasAttPrompt, isFalse);
    expect(PrivacyAudit.facebookAudienceNetworkAllowed, isFalse);
    expect(PrivacyAudit.admobNonPersonalizedAds, isTrue);
    expect(PrivacyAudit.videosUploadedByKinora, isFalse);
  });

  test('preference migration copies legacy keys once', () async {
    PreferenceKeys.debugResetMigrationFlag();
    SharedPreferences.setMockInitialValues({
      'shrec_theme_mode': 'light',
      'shrec_recording_countdown_seconds': 5,
      'shrec_privacy_clip_abc': '{"assetId":"abc"}',
    });
    final prefs = await SharedPreferences.getInstance();
    await PreferenceKeys.migrateIfNeeded(prefs);
    expect(prefs.getString(PreferenceKeys.themeMode), 'light');
    expect(prefs.getInt(PreferenceKeys.countdownSeconds), 5);
    expect(prefs.getString('${PreferenceKeys.privacyClipPrefix}abc'),
        '{"assetId":"abc"}');
  });

  test('capture marker session stamps offsets and ignores double taps', () {
    final session = CaptureMarkerSession();
    session.begin(at: DateTime.now().subtract(const Duration(seconds: 12)));
    final first = session.stamp();
    expect(first, isNotNull);
    expect(first!.offset.inSeconds, greaterThanOrEqualTo(11));
    expect(session.stamp(), isNull); // within debounce
    expect(session.count, 1);
    final taken = session.takeMarkers();
    expect(taken, hasLength(1));
    expect(session.count, 0);
  });

  test('marker store round-trips asset bundles', () async {
    SharedPreferences.setMockInitialValues({});
    PreferenceKeys.debugResetMigrationFlag();
    final store = CaptureMarkerStore(
      preferences: await SharedPreferences.getInstance(),
    );
    await store.saveForAsset('clip-9', [
      const CaptureMarker(offset: Duration(seconds: 4), label: 'intro'),
      const CaptureMarker(offset: Duration(seconds: 40)),
    ]);
    final markers = await store.markersFor('clip-9');
    expect(markers, hasLength(2));
    expect(markers.first.timecode, '00:04');
    await store.forget('clip-9');
    expect(await store.markersFor('clip-9'), isEmpty);
  });

  test('library duration buckets filter correctly', () {
    final items = [12, 90, 400];
    expect(
      LibraryFilters.byDurationBucket(
        items: items,
        durationSecondsOf: (v) => v,
        bucket: ClipDurationBucket.underOneMinute,
      ),
      [12],
    );
    expect(
      LibraryFilters.byDurationBucket(
        items: items,
        durationSecondsOf: (v) => v,
        bucket: ClipDurationBucket.oneToFive,
      ),
      [90],
    );
    expect(
      LibraryFilters.byDurationBucket(
        items: items,
        durationSecondsOf: (v) => v,
        bucket: ClipDurationBucket.overFive,
      ),
      [400],
    );
  });
}
