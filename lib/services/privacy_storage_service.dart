import 'package:shared_preferences/shared_preferences.dart';

import '../core/storage/preference_keys.dart';
import '../models/privacy_video_state.dart';

/// Persists per-clip privacy state on device (blur regions, scan scores, status).
class PrivacyStorageService {
  PrivacyStorageService._();
  static final PrivacyStorageService instance = PrivacyStorageService._();

  Future<SharedPreferences> _prefs() async {
    final prefs = await SharedPreferences.getInstance();
    await PreferenceKeys.migrateIfNeeded(prefs);
    return prefs;
  }

  Future<PrivacyVideoState> load(String assetId) async {
    final prefs = await _prefs();
    final raw =
        prefs.getString('${PreferenceKeys.privacyClipPrefix}$assetId');
    return PrivacyVideoState.fromJsonString(raw) ??
        PrivacyVideoState.unreviewed(assetId);
  }

  Future<Map<String, PrivacyVideoState>> loadMany(Iterable<String> assetIds) async {
    final prefs = await _prefs();
    final result = <String, PrivacyVideoState>{};
    for (final id in assetIds) {
      final raw = prefs.getString('${PreferenceKeys.privacyClipPrefix}$id');
      result[id] = PrivacyVideoState.fromJsonString(raw) ??
          PrivacyVideoState.unreviewed(id);
    }
    return result;
  }

  Future<void> save(PrivacyVideoState state) async {
    final prefs = await _prefs();
    await prefs.setString(
      '${PreferenceKeys.privacyClipPrefix}${state.assetId}',
      state.toJsonString(),
    );
  }

  Future<int> countNeedingReview(Iterable<String> assetIds) async {
    final states = await loadMany(assetIds);
    return states.values.where((s) => s.needsReview).length;
  }

  Future<int> countProtected(Iterable<String> assetIds) async {
    final states = await loadMany(assetIds);
    return states.values
        .where(
          (s) =>
              s.status == PrivacyClipStatus.protected ||
              s.status == PrivacyClipStatus.safeToShare,
        )
        .length;
  }
}
