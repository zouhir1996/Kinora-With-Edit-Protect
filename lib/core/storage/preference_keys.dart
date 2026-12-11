import 'package:shared_preferences/shared_preferences.dart';

/// Preference keys with one-shot migration from legacy `shrec_*` names.
abstract final class PreferenceKeys {
  static const themeMode = 'kinora_theme_mode';
  static const recordingPreset = 'kinora_recording_quality_preset';
  static const countdownSeconds = 'kinora_recording_countdown_seconds';
  static const privacyPrompt = 'kinora_post_record_privacy_prompt';
  static const inAppMic = 'kinora_in_app_mic_enabled';
  static const introComplete = 'kinora_intro_complete_v1';
  static const privacyClipPrefix = 'kinora_privacy_clip_';
  static const captureMarkers = 'kinora_capture_markers_v1';

  static const _legacy = <String, String>{
    'shrec_theme_mode': themeMode,
    'shrec_recording_quality_preset': recordingPreset,
    'shrec_recording_countdown_seconds': countdownSeconds,
    'shrec_post_record_privacy_prompt': privacyPrompt,
    'shrec_in_app_mic_enabled': inAppMic,
    'shrec_onboarding_complete': introComplete,
  };

  static bool _migrated = false;

  /// Copies legacy values into Kinora keys once per process.
  static Future<void> migrateIfNeeded([SharedPreferences? prefs]) async {
    if (_migrated) return;
    final store = prefs ?? await SharedPreferences.getInstance();
    for (final entry in _legacy.entries) {
      if (store.containsKey(entry.value)) continue;
      if (!store.containsKey(entry.key)) continue;
      final value = store.get(entry.key);
      if (value is String) {
        await store.setString(entry.value, value);
      } else if (value is int) {
        await store.setInt(entry.value, value);
      } else if (value is bool) {
        await store.setBool(entry.value, value);
      } else if (value is double) {
        await store.setDouble(entry.value, value);
      } else if (value is List<String>) {
        await store.setStringList(entry.value, value);
      }
    }

    // Privacy clip maps used a prefix; copy remaining keys once.
    for (final key in store.getKeys()) {
      if (!key.startsWith('shrec_privacy_clip_')) continue;
      final next = privacyClipPrefix + key.substring('shrec_privacy_clip_'.length);
      if (store.containsKey(next)) continue;
      final value = store.getString(key);
      if (value != null) await store.setString(next, value);
    }
    _migrated = true;
  }

  /// Test-only reset.
  static void debugResetMigrationFlag() => _migrated = false;
}
