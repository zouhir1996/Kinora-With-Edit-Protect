import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/preference_keys.dart';

class CaptureMarker {
  const CaptureMarker({
    required this.offset,
    this.label,
  });

  final Duration offset;
  final String? label;

  Map<String, dynamic> toJson() => {
        'ms': offset.inMilliseconds,
        if (label != null && label!.isNotEmpty) 'label': label,
      };

  factory CaptureMarker.fromJson(Map<String, dynamic> json) {
    return CaptureMarker(
      offset: Duration(milliseconds: (json['ms'] as num?)?.toInt() ?? 0),
      label: json['label'] as String?,
    );
  }

  String get timecode {
    final total = offset.inSeconds;
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

class CaptureMarkerBundle {
  const CaptureMarkerBundle({
    required this.assetId,
    required this.markers,
    required this.capturedAtMs,
  });

  final String assetId;
  final List<CaptureMarker> markers;
  final int capturedAtMs;

  Map<String, dynamic> toJson() => {
        'assetId': assetId,
        'capturedAtMs': capturedAtMs,
        'markers': markers.map((m) => m.toJson()).toList(),
      };

  factory CaptureMarkerBundle.fromJson(Map<String, dynamic> json) {
    final raw = json['markers'];
    final markers = raw is List
        ? raw
            .whereType<Map>()
            .map((e) => CaptureMarker.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <CaptureMarker>[];
    return CaptureMarkerBundle(
      assetId: json['assetId']?.toString() ?? '',
      markers: markers,
      capturedAtMs: (json['capturedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Live markers for the current recording session (in memory).
class CaptureMarkerSession {
  CaptureMarkerSession();

  static final CaptureMarkerSession instance = CaptureMarkerSession();

  DateTime? _startedAt;
  final List<CaptureMarker> _markers = [];

  List<CaptureMarker> get markers => List.unmodifiable(_markers);
  int get count => _markers.length;
  bool get isTracking => _startedAt != null;

  void begin({DateTime? at}) {
    _startedAt = at ?? DateTime.now();
    _markers.clear();
  }

  void end() {
    _startedAt = null;
  }

  CaptureMarker? stamp({String? label}) {
    final start = _startedAt;
    if (start == null) return null;
    final marker = CaptureMarker(
      offset: DateTime.now().difference(start),
      label: label,
    );
    // Ignore accidental double-taps within 400ms.
    if (_markers.isNotEmpty &&
        (marker.offset - _markers.last.offset).abs() <
            const Duration(milliseconds: 400)) {
      return null;
    }
    _markers.add(marker);
    return marker;
  }

  List<CaptureMarker> takeMarkers() {
    final copy = List<CaptureMarker>.from(_markers);
    _markers.clear();
    return copy;
  }

  void clear() {
    _markers.clear();
    _startedAt = null;
  }
}

/// Persists marker bundles against Photos asset ids.
class CaptureMarkerStore {
  CaptureMarkerStore({SharedPreferences? preferences})
      : _preferences = preferences;

  static final CaptureMarkerStore instance = CaptureMarkerStore();

  SharedPreferences? _preferences;

  Future<SharedPreferences> _prefs() async {
    final store = _preferences ??= await SharedPreferences.getInstance();
    await PreferenceKeys.migrateIfNeeded(store);
    return store;
  }

  Future<Map<String, CaptureMarkerBundle>> loadAll() async {
    final prefs = await _prefs();
    final raw = prefs.getString(PreferenceKeys.captureMarkers);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final out = <String, CaptureMarkerBundle>{};
      for (final entry in decoded.entries) {
        final value = entry.value;
        if (value is! Map) continue;
        final bundle = CaptureMarkerBundle.fromJson(
          Map<String, dynamic>.from(value),
        );
        if (bundle.assetId.isEmpty || bundle.markers.isEmpty) continue;
        out[bundle.assetId] = bundle;
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  Future<List<CaptureMarker>> markersFor(String assetId) async {
    final all = await loadAll();
    return all[assetId]?.markers ?? const [];
  }

  Future<void> saveForAsset(String assetId, List<CaptureMarker> markers) async {
    if (assetId.isEmpty || markers.isEmpty) return;
    final prefs = await _prefs();
    final all = await loadAll();
    all[assetId] = CaptureMarkerBundle(
      assetId: assetId,
      markers: markers,
      capturedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await _write(prefs, all);
  }

  /// Attaches the current session markers to the newest library clip when the
  /// import path does not return an asset id (ReplayKit → Photos).
  Future<String?> attachToNewestClip({
    required Future<List<({String id, DateTime createdAt})>> Function() loadIds,
    Duration maxAge = const Duration(minutes: 3),
  }) async {
    final markers = CaptureMarkerSession.instance.takeMarkers();
    CaptureMarkerSession.instance.end();
    if (markers.isEmpty) return null;

    final clips = await loadIds();
    if (clips.isEmpty) return null;
    final sorted = [...clips]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final newest = sorted.first;
    final age = DateTime.now().difference(newest.createdAt).abs();
    if (age > maxAge) {
      await saveForAsset(
        'pending:${newest.createdAt.millisecondsSinceEpoch}',
        markers,
      );
      return null;
    }
    await saveForAsset(newest.id, markers);
    return newest.id;
  }

  Future<void> forget(String assetId) async {
    final prefs = await _prefs();
    final all = await loadAll();
    if (all.remove(assetId) == null) return;
    await _write(prefs, all);
  }

  Future<void> _write(
    SharedPreferences prefs,
    Map<String, CaptureMarkerBundle> all,
  ) async {
    final encoded = {
      for (final entry in all.entries) entry.key: entry.value.toJson(),
    };
    await prefs.setString(PreferenceKeys.captureMarkers, jsonEncode(encoded));
  }
}
