import 'package:flutter/foundation.dart';

import '../features/capture/domain/capture_markers.dart';

/// App-wide recording state for the global indicator overlay.
class RecordingStatusController extends ChangeNotifier {
  bool _isActive = false;
  bool _isRecording = false;
  bool _broadcastActive = false;
  bool _appOnlyRecording = false;
  String _statusLabel = '';
  int _markerCount = 0;

  bool get isActive => _isActive;
  bool get isRecording => _isRecording;
  bool get broadcastActive => _broadcastActive;
  bool get appOnlyRecording => _appOnlyRecording;
  String get statusLabel => _statusLabel;
  int get markerCount => _markerCount;

  /// True when samples are actually being captured (not just the picker).
  bool get canStampMarker => _isRecording;

  void update({
    required bool isActive,
    required bool isRecording,
    required bool broadcastActive,
    required bool appOnlyRecording,
    required String statusLabel,
  }) {
    final wasRecording = _isRecording;
    if (_isActive == isActive &&
        _isRecording == isRecording &&
        _broadcastActive == broadcastActive &&
        _appOnlyRecording == appOnlyRecording &&
        _statusLabel == statusLabel) {
      return;
    }

    if (isRecording && !wasRecording) {
      CaptureMarkerSession.instance.begin();
      _markerCount = 0;
    } else if (!isRecording && wasRecording) {
      // Keep session markers until import attaches them.
      _markerCount = CaptureMarkerSession.instance.count;
    }

    _isActive = isActive;
    _isRecording = isRecording;
    _broadcastActive = broadcastActive;
    _appOnlyRecording = appOnlyRecording;
    _statusLabel = statusLabel;
    notifyListeners();
  }

  CaptureMarker? stampMarker({String? label}) {
    if (!canStampMarker) return null;
    final marker = CaptureMarkerSession.instance.stamp(label: label);
    if (marker == null) return null;
    _markerCount = CaptureMarkerSession.instance.count;
    notifyListeners();
    return marker;
  }

  void clear() {
    CaptureMarkerSession.instance.clear();
    _markerCount = 0;
    update(
      isActive: false,
      isRecording: false,
      broadcastActive: false,
      appOnlyRecording: false,
      statusLabel: '',
    );
  }
}

final recordingStatusController = RecordingStatusController();
