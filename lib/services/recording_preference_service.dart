import 'package:shared_preferences/shared_preferences.dart';

import '../core/storage/preference_keys.dart';
import '../models/recording_preset.dart';

/// User preferences for recording UX (countdown, quality, privacy prompt).
abstract final class RecordingPreferenceService {
  static Future<SharedPreferences> _prefs() async {
    final prefs = await SharedPreferences.getInstance();
    await PreferenceKeys.migrateIfNeeded(prefs);
    return prefs;
  }

  static Future<RecordingPreset> loadPreset() async {
    final prefs = await _prefs();
    return RecordingPresetDetails.fromId(
      prefs.getString(PreferenceKeys.recordingPreset),
    );
  }

  static Future<void> savePreset(RecordingPreset preset) async {
    final prefs = await _prefs();
    await prefs.setString(PreferenceKeys.recordingPreset, preset.id);
  }

  /// 0 = no countdown. Allowed values: 0, 3, 5.
  static Future<int> loadCountdownSeconds() async {
    final prefs = await _prefs();
    final value = prefs.getInt(PreferenceKeys.countdownSeconds) ?? 3;
    if (value == 0 || value == 3 || value == 5) return value;
    return 3;
  }

  static Future<void> saveCountdownSeconds(int seconds) async {
    final prefs = await _prefs();
    await prefs.setInt(PreferenceKeys.countdownSeconds, seconds);
  }

  static Future<bool> loadPostRecordPrivacyPrompt() async {
    final prefs = await _prefs();
    return prefs.getBool(PreferenceKeys.privacyPrompt) ?? true;
  }

  static Future<void> savePostRecordPrivacyPrompt(bool enabled) async {
    final prefs = await _prefs();
    await prefs.setBool(PreferenceKeys.privacyPrompt, enabled);
  }

  static Future<bool> loadInAppMicEnabled() async {
    final prefs = await _prefs();
    return prefs.getBool(PreferenceKeys.inAppMic) ?? true;
  }

  static Future<void> saveInAppMicEnabled(bool enabled) async {
    final prefs = await _prefs();
    await prefs.setBool(PreferenceKeys.inAppMic, enabled);
  }
}
