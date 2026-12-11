import 'dart:io';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../config/app_config.dart';
import '../../config/build_features.dart';
import '../../controllers/recording_status_controller.dart';
import '../../core/library/session_shelf.dart';
import '../../features/capture/domain/capture_markers.dart';
import '../../features/capture/working_set_card.dart';
import '../../services/video_library_service.dart';
import '../../models/broadcast_audio_debug_report.dart';
import '../../models/recording_preset.dart';
import '../../services/ad_service.dart';
import '../../services/recording_preference_service.dart';
import '../../services/recording_service.dart';
import '../../services/replaykit_service.dart';
import '../../shared/widgets/studio_masthead.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_design.dart';
import '../../theme/context_extensions.dart';
import '../../widgets/appearance_sheet.dart';
import '../../widgets/broadcast_stop_help_dialog.dart';
import '../../widgets/recording_countdown_overlay.dart';
import '../../widgets/recording_help_dialog.dart';
import '../../widgets/recording_session_summary.dart';
import 'broadcast_audio_debug_panel.dart';

class RecordScreen extends StatefulWidget {
  const RecordScreen({
    super.key,
    this.onRecordingSaved,
    this.onOpenLibrary,
    this.onOpenPrivacy,
    this.onOpenStudio,
    this.isTabActive = true,
  });

  final VoidCallback? onRecordingSaved;
  final VoidCallback? onOpenLibrary;
  final VoidCallback? onOpenPrivacy;
  final VoidCallback? onOpenStudio;
  final bool isTabActive;

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> with WidgetsBindingObserver {
  final RecordingService _recordingService = RecordingService();
  final ReplayKitService _replayKitService = ReplayKitService();
  bool _isRecording = false;
  bool _appOnlyRecording = false;
  bool _broadcastActive = false;
  bool _replayKitAvailable = false;
  bool _isSimulator = false;
  String _statusText = 'Ready to record';
  Timer? _broadcastStatusTimer;
  Timer? _elapsedTimer;
  Duration _elapsed = Duration.zero;
  DateTime? _recordingStartedAt;
  String _previousBroadcastStatus = 'idle';
  BroadcastAudioTestMode _broadcastAudioMode = BroadcastAudioTestMode.micOnly;
  RecordingPreset _preset = RecordingPreset.standard;
  int _countdownSeconds = 3;
  bool _privacyPromptEnabled = true;
  bool _inAppMicEnabled = true;
  bool _hevcAvailable = false;
  bool _startingBroadcast = false;
  int _pinnedCount = 0;

  bool get _showBroadcastDebugTools => BuildFeatures.showBroadcastAudioDebugTools;

  /// Release uses micOnly (confirmed working). Developer tools can override for testing.
  BroadcastAudioTestMode get _activeBroadcastAudioMode {
    if (_showBroadcastDebugTools) {
      return _broadcastAudioMode;
    }
    return BroadcastAudioTestMode.micOnly;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadPreferences());
    _checkRuntime();
    // Keep polling even when another tab is selected so leaving the Record
    // tab (or backgrounding) does not drop broadcast status tracking.
    _startBroadcastStatusSync();
    if (Platform.isIOS) {
      unawaited(_applyBroadcastAudioModeToNative());
    }
  }

  Future<void> _loadPreferences() async {
    final preset = await RecordingPreferenceService.loadPreset();
    final countdown = await RecordingPreferenceService.loadCountdownSeconds();
    final privacyPrompt =
        await RecordingPreferenceService.loadPostRecordPrivacyPrompt();
    final mic = await RecordingPreferenceService.loadInAppMicEnabled();
    final hevc = Platform.isIOS
        ? await _replayKitService.isHEVCEncodeAvailable()
        : false;
    final shelf = await SessionShelfStore.instance.load();
    if (!mounted) return;
    setState(() {
      _preset = preset;
      _countdownSeconds = countdown;
      _privacyPromptEnabled = privacyPrompt;
      _inAppMicEnabled = mic;
      _hevcAvailable = hevc;
      _pinnedCount = shelf.count;
    });
    await _replayKitService.setBroadcastQualityPreset(
      preset,
      preferHEVC: preset.preferHEVC,
    );
    await _replayKitService.setInAppMicrophoneEnabled(mic);
  }

  Future<void> _selectPreset(RecordingPreset preset) async {
    setState(() => _preset = preset);
    await RecordingPreferenceService.savePreset(preset);
    await _replayKitService.setBroadcastQualityPreset(
      preset,
      preferHEVC: preset.preferHEVC,
    );
  }

  Future<void> _cycleCountdown() async {
    final next = switch (_countdownSeconds) {
      0 => 3,
      3 => 5,
      _ => 0,
    };
    setState(() => _countdownSeconds = next);
    await RecordingPreferenceService.saveCountdownSeconds(next);
  }

  @override
  void didUpdateWidget(covariant RecordScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isTabActive == widget.isTabActive) return;
    if (widget.isTabActive) {
      unawaited(_syncBroadcastStatus());
      unawaited(_refreshShelfCount());
    }
  }

  Future<void> _refreshShelfCount() async {
    final shelf = await SessionShelfStore.instance.load();
    if (!mounted) return;
    setState(() => _pinnedCount = shelf.count);
  }

  Future<void> _applyBroadcastAudioModeToNative() async {
    await _replayKitService.setBroadcastAudioMode(_activeBroadcastAudioMode);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _broadcastStatusTimer?.cancel();
    _elapsedTimer?.cancel();
    // Never clear an active broadcast indicator — system capture must keep
    // running after the Record tab (or app UI) is torn down.
    if (!_broadcastActive) {
      recordingStatusController.clear();
    }
    super.dispose();
  }

  void _syncElapsedTimer({required bool isActive}) {
    if (isActive) {
      _recordingStartedAt ??= DateTime.now();
      _elapsedTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _recordingStartedAt == null) return;
        setState(() {
          _elapsed = DateTime.now().difference(_recordingStartedAt!);
        });
      });
      return;
    }
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    _recordingStartedAt = null;
    if (_elapsed != Duration.zero) {
      _elapsed = Duration.zero;
    }
  }

  static String _formatElapsed(Duration elapsed) {
    final hours = elapsed.inHours;
    final minutes = elapsed.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = elapsed.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  void _publishGlobalRecordingStatus() {
    final isActive = _isRecording || _broadcastActive;
    // Elapsed timer tracks real capture only — not the broadcast picker.
    _syncElapsedTimer(isActive: _isRecording);
    recordingStatusController.update(
      isActive: isActive,
      isRecording: _isRecording,
      broadcastActive: _broadcastActive,
      appOnlyRecording: _appOnlyRecording,
      statusLabel: _statusText,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_importPendingRecordingOnResume());
        unawaited(_syncBroadcastStatus());
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        // Only when truly backgrounded — not on transient `inactive` (Control
        // Center, permission sheets). In-app capture cannot continue outside
        // Leave this app; full-device broadcast must keep running.
        if (_appOnlyRecording) {
          unawaited(_stopInAppRecordingBecauseLeftApp());
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  Future<void> _stopInAppRecordingBecauseLeftApp() async {
    if (!_appOnlyRecording) return;
    final result = await _recordingService.stopAppOnlyRecording();
    if (!mounted) return;
    setState(() {
      _appOnlyRecording = false;
      _isRecording = false;
      _statusText = result.success
          ? 'In-app clip saved — use Start Recording to capture outside the app'
          : 'Ready to record';
    });
    _publishGlobalRecordingStatus();
    if (result.success) {
      await _attachCaptureMarkers();
      widget.onRecordingSaved?.call();
    }
  }

  Future<void> _attachCaptureMarkers() async {
    final library = VideoLibraryService();
    await CaptureMarkerStore.instance.attachToNewestClip(
      loadIds: () async {
        if (!await library.hasPermission()) return const [];
        final videos = await library.loadVideos(size: 12);
        return [
          for (final video in videos)
            (id: video.id, createdAt: video.createDateTime),
        ];
      },
    );
  }

  Future<void> _importPendingRecordingOnResume() async {
    final info = await _replayKitService.getBroadcastInfo();
    if (info.status != 'saved_to_container' &&
        info.status != 'saved' &&
        info.status != 'error') {
      return;
    }
    final imported = await _replayKitService.importPendingBroadcastRecording();
    if (!mounted) return;
    if (imported) {
      await _attachCaptureMarkers();
      widget.onRecordingSaved?.call();
      await _replayKitService.setBroadcastStatus('idle');
      if (mounted) {
        await _showSessionSummary();
      }
    }
    if (_showBroadcastDebugTools) {
      await _showBroadcastAudioDebugReport();
    }
  }

  Future<void> _showSessionSummary() async {
    final report = await _replayKitService.getBroadcastQualityReport();
    if (!mounted) return;
    final action = await showRecordingSessionSummary(
      context,
      report: report,
      offerPrivacyReview: _privacyPromptEnabled,
    );
    if (!mounted) return;
    switch (action) {
      case RecordingSessionAction.openClips:
        widget.onOpenLibrary?.call();
      case RecordingSessionAction.reviewPrivacy:
        widget.onOpenPrivacy?.call();
      case RecordingSessionAction.done:
      case null:
        break;
    }
  }

  Future<void> _checkRuntime() async {
    if (!Platform.isIOS) return;
    final isSimulator = await _replayKitService.isSimulator();
    final available = await _replayKitService.isAvailable();
    if (!mounted) return;
    setState(() {
      _isSimulator = isSimulator;
      _replayKitAvailable = available && !isSimulator;
      if (isSimulator) {
        // Keep short: chip sits inside the capture ring (tight on SE).
        _statusText = 'Use physical iPhone';
      }
    });
  }

  void _startBroadcastStatusSync() {
    if (!Platform.isIOS) return;
    _broadcastStatusTimer?.cancel();
    _broadcastStatusTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _syncBroadcastStatus(),
    );
  }

  Future<void> _syncBroadcastStatus() async {
    if (!Platform.isIOS) return;
    final info = await _replayKitService.getBroadcastInfo();
    if (!mounted) return;

    var isRecording = _appOnlyRecording;
    var broadcastActive = info.isBroadcastActive;
    var text = _statusText;

    switch (info.status) {
      case 'recording':
        isRecording = true;
        broadcastActive = true;
        text = 'Capturing clip…';
        break;
      case 'paused':
        isRecording = true;
        broadcastActive = true;
        text = 'Broadcast paused';
        break;
      case 'saving':
        isRecording = true;
        broadcastActive = true;
        text = 'Saving recording…';
        break;
      case 'requested':
        isRecording = false;
        broadcastActive = true;
        text = 'Confirm broadcast in Apple’s picker';
        break;
      case 'saved':
      case 'saved_to_container':
        isRecording = false;
        broadcastActive = false;
        text = 'Saved to Photos';
        if (_previousBroadcastStatus != 'saved' &&
            _previousBroadcastStatus != 'saved_to_container') {
          await _handleRecordingSaved();
        }
        break;
      case 'error':
        isRecording = false;
        broadcastActive = false;
        text = info.lastError ?? 'Recording failed';
        if (_showBroadcastDebugTools && _previousBroadcastStatus != 'error') {
          unawaited(_showBroadcastAudioDebugReport());
        }
        break;
      case 'stopped':
        isRecording = false;
        broadcastActive = false;
        text = 'Broadcast stopped';
        break;
      default:
        if (_appOnlyRecording) {
          isRecording = true;
          text = 'Recording in-app only…';
        } else if (!broadcastActive) {
          text = 'Ready to record';
        }
    }

    if (info.shouldRefreshVideos) {
      final consumed = await _replayKitService.consumeVideosRefreshFlag();
      if (consumed && mounted) {
        widget.onRecordingSaved?.call();
      }
    }

    _previousBroadcastStatus = info.status;

    if (isRecording != _isRecording ||
        broadcastActive != _broadcastActive ||
        text != _statusText) {
      setState(() {
        _isRecording = isRecording;
        _broadcastActive = broadcastActive;
        _statusText = text;
      });
    }

    // Count elapsed only while capturing (not while Apple’s picker is open).
    _syncElapsedTimer(isActive: isRecording);
    recordingStatusController.update(
      isActive: isRecording || broadcastActive,
      isRecording: isRecording,
      broadcastActive: broadcastActive,
      appOnlyRecording: _appOnlyRecording,
      statusLabel: text,
    );
  }

  Future<void> _handleRecordingSaved() async {
    if (!mounted) return;

    final imported = await _replayKitService.importPendingBroadcastRecording();
    if (!mounted) return;

    if (imported) {
      await _attachCaptureMarkers();
      widget.onRecordingSaved?.call();
      await _replayKitService.consumeVideosRefreshFlag();
      await _replayKitService.setBroadcastStatus('idle');
    }

    if (!mounted) return;
    if (_showBroadcastDebugTools) {
      await _showBroadcastAudioDebugReport();
    }

    if (!mounted) return;
    if (imported) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Clip saved to Photos. Open Library to review markers.'),
        ),
      );
    }
  }

  Future<void> _showBroadcastAudioDebugReport() async {
    if (!_showBroadcastDebugTools || !Platform.isIOS || !mounted) return;
    final report = await _replayKitService.getBroadcastAudioDebugReport();
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Broadcast audio debug'),
        content: SingleChildScrollView(
          child: SelectableText(
            '${report.summaryText}\nDiagnosis: ${report.diagnosisHint}',
            style: const TextStyle(fontFamily: 'Menlo', fontSize: 12, height: 1.35),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _onBroadcastAudioModeChanged(BroadcastAudioTestMode mode) async {
    setState(() => _broadcastAudioMode = mode);
    await _replayKitService.setBroadcastAudioMode(mode);
  }

  Future<void> _showRecordingHelp() async {
    await showRecordingHelpDialog(context, isSimulator: _isSimulator);
  }

  Future<void> _showAppSettingsPrompt() async {
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Permission Required'),
          content: const Text(
            'Please allow Photos access to save recordings. You can enable it from app settings.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                PhotoManager.openSetting();
              },
              child: const Text('Open Settings'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showBroadcastStopHelp() async {
    await showBroadcastStopHelpDialog(context);
  }

  Future<void> _startFullDeviceRecording() async {
    if (_startingBroadcast) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start screen recording'),
        content: Text(
          'Quality: ${_preset.label}\n'
          '${_preset.subtitle}\n\n'
          'Full-device capture continues after you leave '
          '${AppConfig.appDisplayName} (home screen, other apps). Stop only '
          'from the red status bar or Control Center, then reopen '
          '${AppConfig.appDisplayName} to import.\n\n'
          'Next steps:\n'
          '1. Countdown (if enabled), then Apple’s broadcast menu.\n'
          '2. Turn Microphone ON if you need voice.\n'
          '3. Select ${AppConfig.appDisplayName} → Start Broadcast.\n'
          '4. You can leave this app — recording keeps going.\n\n'
          'App audio: enable Microphone in Apple’s sheet for voice. '
          'System/app audio mixing is limited by ReplayKit.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Start Recording'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // Rewarded ad for "Record": runs before the countdown / Apple's broadcast
    // picker, only on the START path (never when stopping). Fail-open.
    await AdService.instance.rewarded('record_start');
    if (!mounted) return;

    final countdownOk = await showRecordingCountdown(
      context,
      seconds: _countdownSeconds,
    );
    if (!countdownOk || !mounted) return;

    setState(() => _startingBroadcast = true);
    try {
      await _replayKitService.setBroadcastAudioMode(_activeBroadcastAudioMode);
      final result = await _recordingService.startFullDeviceRecording(
        preset: _preset,
      );
      if (!mounted) return;
      if (result.success) {
        setState(() => _statusText = 'Confirm broadcast in Apple’s picker');
        unawaited(_syncBroadcastStatus());
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.error ?? 'Could not open broadcast picker.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _startingBroadcast = false);
    }
  }

  Future<void> _toggleRecording() async {
    if (Platform.isIOS) {
      final isSimulator = await _replayKitService.isSimulator();
      if (!mounted) return;
      if (isSimulator) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Creating a clip requires a physical iPhone. It does not work in the iOS Simulator.',
            ),
            duration: Duration(seconds: 4),
          ),
        );
        return;
      }

      if (_broadcastActive || (_isRecording && !_appOnlyRecording)) {
        await _showBroadcastStopHelp();
        return;
      }

      if (_appOnlyRecording) {
        final result = await _recordingService.stopAppOnlyRecording();
        if (!mounted) return;
        if (result.success) {
          setState(() {
            _appOnlyRecording = false;
            _isRecording = false;
            _statusText = 'Saved to Photos';
          });
          _publishGlobalRecordingStatus();
          widget.onRecordingSaved?.call();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('In-app recording saved to Photos.')),
          );
        } else {
          setState(() {
            _appOnlyRecording = false;
            _isRecording = false;
            _statusText = 'Ready to record';
          });
          _publishGlobalRecordingStatus();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(result.error ?? 'Failed to stop recording.')),
          );
        }
        return;
      }

      final hasAccess = await _recordingService.requestMediaPermissions();
      if (!mounted) return;
      if (!hasAccess) {
        await _showAppSettingsPrompt();
        return;
      }

      await _startFullDeviceRecording();
      return;
    }

    if (_isRecording) {
      final result = await _recordingService.stop();
      if (!mounted) return;

      if (result.success) {
        setState(() {
          _isRecording = false;
          _statusText = 'Saved to Photos';
        });
        _publishGlobalRecordingStatus();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Recording saved to Photos.')),
        );
      } else {
        setState(() {
          _isRecording = false;
          _statusText = 'Ready to record';
        });
        _publishGlobalRecordingStatus();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.error ?? 'Failed to stop capture.')),
        );
      }
      return;
    }

    final hasAccess = await _recordingService.requestMediaPermissions();
    if (!mounted) return;
    if (!hasAccess) {
      await _showAppSettingsPrompt();
      return;
    }

    final result = await _recordingService.start();
    if (!mounted) return;
    if (result.success) {
      setState(() {
        _isRecording = true;
        _statusText = 'Recording...';
      });
      _publishGlobalRecordingStatus();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.error ?? 'Could not start recording.')),
      );
    }
  }

  Future<void> _startAppOnlyRecording() async {
    final isSimulator = await _replayKitService.isSimulator();
    if (!mounted) return;
    if (isSimulator) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('In-app recording requires a physical iPhone.'),
        ),
      );
      return;
    }

    if (_broadcastActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Stop the broadcast before starting in-app recording.'),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('In-app capture only'),
        content: Text(
          'In-app recording captures ${AppConfig.appDisplayName} only and '
          'stops when you leave the app.\n\n'
          'To record your home screen and other apps, cancel and tap '
          'Start Recording (full-device broadcast) instead.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Record in-app'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // Rewarded ad for "Record" (in-app start). Fail-open, start path only.
    await AdService.instance.rewarded('record_start_in_app');
    if (!mounted) return;

    final hasAccess = await _recordingService.requestMediaPermissions();
    if (!mounted) return;
    if (!hasAccess) {
      await _showAppSettingsPrompt();
      return;
    }

    final result = await _recordingService.startAppOnlyRecording();
    if (!mounted) return;
    if (result.success) {
      setState(() {
        _appOnlyRecording = true;
        _isRecording = true;
        _statusText = 'Recording in-app only…';
      });
      _publishGlobalRecordingStatus();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.error ?? 'Could not start in-app recording.')),
      );
    }
  }

  VoidCallback? get _primaryCaptureAction {
    if (_isSimulator || _startingBroadcast) return null;
    if (_broadcastActive || (_isRecording && !_appOnlyRecording)) {
      return _showBroadcastStopHelp;
    }
    if (_appOnlyRecording) {
      return () => unawaited(_toggleRecording());
    }
    return () => unawaited(_startFullDeviceRecording());
  }

  String get _primaryCaptureLabel {
    if (_broadcastActive || (_isRecording && !_appOnlyRecording)) {
      return 'How to stop';
    }
    if (_appOnlyRecording) return 'Stop in-app';
    if (_startingBroadcast) return 'Opening…';
    return 'Start capture';
  }

  String get _presetDetail {
    final hevcNote = _preset.preferHEVC && _hevcAvailable
        ? ' · HEVC on this device'
        : _preset.preferHEVC
            ? ' · HEVC unavailable — H.264 fallback'
            : '';
    return _preset.subtitle + hevcNote;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isActive = _isRecording || _broadcastActive;
    final topInset = MediaQuery.paddingOf(context).top;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return ColoredBox(
      color: palette.background,
      child: Column(
        children: [
          _CaptureTopBar(
            topInset: topInset,
            onAppearance: () => showAppearanceSheet(context),
            onHelp: _showRecordingHelp,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stageHeight = (constraints.maxHeight * 0.42)
                    .clamp(210.0, 320.0)
                    .toDouble();

                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.only(bottom: 12 + keyboardInset),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_isSimulator)
                          const Padding(
                            padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
                            child: _SimulatorNotice(),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _CaptureStage(
                            height: stageHeight,
                            isActive: isActive,
                            isRecording: _isRecording,
                            broadcastActive: _broadcastActive,
                            statusText: _statusText,
                            elapsedLabel:
                                isActive ? _formatElapsed(_elapsed) : null,
                            primaryLabel: _primaryCaptureLabel,
                            onPrimary: _primaryCaptureAction,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _ProfileConsole(
                            preset: _preset,
                            detail: _presetDetail,
                            enabled: !isActive,
                            onSelect: (preset) =>
                                unawaited(_selectPreset(preset)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _SessionToolsRow(
                            countdownSeconds: _countdownSeconds,
                            inAppMicEnabled: _inAppMicEnabled,
                            micEnabled: !isActive,
                            countdownEnabled: !isActive,
                            onCycleCountdown: () =>
                                unawaited(_cycleCountdown()),
                            onMicChanged: (value) async {
                              if (value) {
                                final messenger =
                                    ScaffoldMessenger.of(context);
                                final granted = await _replayKitService
                                    .requestMicrophonePermission();
                                if (!mounted) return;
                                if (!granted) {
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Microphone access is off. Enable it in Settings to record voice in-app.',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                              }
                              setState(() => _inAppMicEnabled = value);
                              await RecordingPreferenceService
                                  .saveInAppMicEnabled(value);
                              await _replayKitService
                                  .setInAppMicrophoneEnabled(value);
                            },
                            showInApp: _replayKitAvailable,
                            inAppEnabled:
                                !_broadcastActive && !_appOnlyRecording,
                            onInApp: () =>
                                unawaited(_startAppOnlyRecording()),
                          ),
                        ),
                        if (Platform.isIOS && _broadcastActive) ...[
                          const SizedBox(height: 12),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 20),
                            child: BroadcastActiveBanner(
                              onHowToStop: _showBroadcastStopHelp,
                            ),
                          ),
                        ],
                        if (_showBroadcastDebugTools &&
                            _replayKitAvailable) ...[
                          const SizedBox(height: 12),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 20),
                            child: BroadcastAudioDebugPanel(
                              selectedMode: _broadcastAudioMode,
                              enabled:
                                  !_broadcastActive && !_appOnlyRecording,
                              onModeChanged: _onBroadcastAudioModeChanged,
                              onViewReport: () => unawaited(
                                _showBroadcastAudioDebugReport(),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _DestinationRail(
                            onStudio: widget.onOpenStudio,
                            onReview: widget.onOpenPrivacy,
                            onLibrary: widget.onOpenLibrary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        WorkingSetCard(
                          count: _pinnedCount,
                          onOpen: widget.onOpenLibrary,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                          child: Text(
                            _broadcastActive
                                ? 'Capture continues outside the app. Stop from the status bar or Control Center.'
                                : _appOnlyRecording
                                    ? 'In-app mode only records this app and ends when you leave.'
                                    : 'Full-device capture uses Apple’s broadcast control. Tap the stage to begin.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.35,
                              color: palette.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CaptureTopBar extends StatelessWidget {
  const _CaptureTopBar({
    required this.topInset,
    required this.onAppearance,
    required this.onHelp,
  });

  final double topInset;
  final VoidCallback onAppearance;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, topInset + 10, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SESSION',
                  style: AppDesign.sectionLabel(palette.accent),
                ),
                const SizedBox(height: 2),
                Text(
                  'Capture',
                  style: AppDesign.displayTitle(palette.textPrimary)
                      .copyWith(fontSize: 28),
                ),
              ],
            ),
          ),
          StudioIconButton(
            icon: Icons.palette_outlined,
            tooltip: 'Appearance',
            onPressed: onAppearance,
          ),
          const SizedBox(width: 6),
          StudioIconButton(
            icon: Icons.help_outline,
            tooltip: 'Help',
            onPressed: onHelp,
          ),
        ],
      ),
    );
  }
}

class _SimulatorNotice extends StatelessWidget {
  const _SimulatorNotice();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.simulatorBannerBg,
        borderRadius: BorderRadius.circular(AppDesign.radiusSm),
        border: Border.all(color: palette.accent.withValues(alpha: 0.3)),
      ),
      child: Text(
        'Simulator detected — use a physical iPhone to record.',
        style: TextStyle(fontSize: 13, color: palette.textPrimary),
      ),
    );
  }
}

class _CaptureStage extends StatefulWidget {
  const _CaptureStage({
    required this.height,
    required this.isActive,
    required this.isRecording,
    required this.broadcastActive,
    required this.statusText,
    required this.primaryLabel,
    required this.onPrimary,
    this.elapsedLabel,
  });

  final double height;
  final bool isActive;
  final bool isRecording;
  final bool broadcastActive;
  final String statusText;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? elapsedLabel;

  @override
  State<_CaptureStage> createState() => _CaptureStageState();
}

class _CaptureStageState extends State<_CaptureStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _sync();
  }

  @override
  void didUpdateWidget(covariant _CaptureStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) _sync();
  }

  void _sync() {
    if (widget.isActive) {
      _pulse.repeat(reverse: true);
    } else {
      _pulse.stop();
      _pulse.value = 1;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final live = widget.isActive;
    final accent = live ? AppColors.recordRed : palette.accent;

    return AnimatedContainer(
      duration: AppDesign.motionMedium,
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: palette.divider),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: live
              ? [
                  const Color(0xFF2A1218),
                  palette.card,
                  const Color(0xFF141820),
                ]
              : [
                  palette.card,
                  palette.elevated,
                  palette.background,
                ],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -40,
            top: -30,
            child: IgnorePointer(
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: live ? 0.18 : 0.08),
                ),
              ),
            ),
          ),
          Positioned(
            left: 18,
            top: 16,
            child: _StageBadge(
              label: live
                  ? (widget.broadcastActive ? 'BROADCAST' : 'IN-APP')
                  : 'READY',
              color: accent,
            ),
          ),
          if (live && widget.elapsedLabel != null)
            Positioned(
              right: 18,
              top: 16,
              child: Text(
                widget.elapsedLabel!,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: palette.textPrimary,
                ),
              ),
            ),
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FadeTransition(
                  opacity: Tween<double>(begin: 0.55, end: 1).animate(_pulse),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: widget.onPrimary,
                      customBorder: const CircleBorder(),
                      child: Ink(
                        width: 118,
                        height: 118,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withValues(alpha: 0.14),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.85),
                            width: 3,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.22),
                              blurRadius: 28,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Icon(
                          live
                              ? Icons.stop_rounded
                              : Icons.fiber_manual_record_rounded,
                          size: live ? 42 : 48,
                          color: accent,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  widget.primaryLabel,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  live ? 'Recording…' : _compactStatus(widget.statusText),
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _compactStatus(String raw) {
    switch (raw) {
      case 'Ready to record':
        return 'Tap to open Apple’s broadcast control';
      case 'Use physical iPhone':
        return 'Needs a physical iPhone';
      case 'Confirm broadcast in Apple’s picker':
        return 'Confirm in Apple’s picker';
      default:
        return raw;
    }
  }
}

class _StageBadge extends StatelessWidget {
  const _StageBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
          color: color,
        ),
      ),
    );
  }
}

class _ProfileConsole extends StatelessWidget {
  const _ProfileConsole({
    required this.preset,
    required this.detail,
    required this.enabled,
    required this.onSelect,
  });

  final RecordingPreset preset;
  final String detail;
  final bool enabled;
  final ValueChanged<RecordingPreset> onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppDesign.premiumCard(
        background: palette.card,
        border: palette.divider,
        shadow: palette.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ENCODE PROFILE', style: AppDesign.sectionLabel(palette.textMuted)),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final value in RecordingPreset.values) ...[
                if (value != RecordingPreset.values.first)
                  const SizedBox(width: 8),
                Expanded(
                  child: _ProfileTile(
                    preset: value,
                    selected: preset == value,
                    enabled: enabled,
                    onTap: () => onSelect(value),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            detail,
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
    required this.preset,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final RecordingPreset preset;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Material(
        color: selected ? palette.accent : palette.elevated,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            child: Column(
              children: [
                Icon(
                  preset.icon,
                  size: 18,
                  color: selected ? palette.onAccent : palette.accent,
                ),
                const SizedBox(height: 6),
                Text(
                  preset.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? palette.onAccent : palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SessionToolsRow extends StatelessWidget {
  const _SessionToolsRow({
    required this.countdownSeconds,
    required this.inAppMicEnabled,
    required this.micEnabled,
    required this.countdownEnabled,
    required this.onCycleCountdown,
    required this.onMicChanged,
    required this.showInApp,
    required this.inAppEnabled,
    required this.onInApp,
  });

  final int countdownSeconds;
  final bool inAppMicEnabled;
  final bool micEnabled;
  final bool countdownEnabled;
  final VoidCallback onCycleCountdown;
  final ValueChanged<bool> onMicChanged;
  final bool showInApp;
  final bool inAppEnabled;
  final VoidCallback onInApp;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: [
        Expanded(
          child: _ToolCard(
            icon: Icons.timer_outlined,
            label: countdownSeconds == 0
                ? 'Countdown off'
                : '${countdownSeconds}s countdown',
            onTap: countdownEnabled ? onCycleCountdown : null,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ToolCard(
            icon: inAppMicEnabled ? Icons.mic_rounded : Icons.mic_off_rounded,
            label: inAppMicEnabled ? 'In-app mic on' : 'In-app mic off',
            trailing: Switch.adaptive(
              value: inAppMicEnabled,
              activeThumbColor: palette.accent,
              onChanged: micEnabled ? onMicChanged : null,
            ),
          ),
        ),
        if (showInApp) ...[
          const SizedBox(width: 8),
          _ToolCard(
            icon: Icons.smartphone_rounded,
            label: 'In-app',
            compact: true,
            onTap: inAppEnabled ? onInApp : null,
          ),
        ],
      ],
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({
    required this.icon,
    required this.label,
    this.onTap,
    this.trailing,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final child = Container(
      constraints: BoxConstraints(minHeight: compact ? 74 : 64),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.divider),
      ),
      child: compact
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: palette.accent),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Icon(icon, size: 18, color: palette.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
    );

    if (onTap == null && trailing != null) return child;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: child,
      ),
    );
  }
}

class _DestinationRail extends StatelessWidget {
  const _DestinationRail({
    this.onStudio,
    this.onReview,
    this.onLibrary,
  });

  final VoidCallback? onStudio;
  final VoidCallback? onReview;
  final VoidCallback? onLibrary;

  @override
  Widget build(BuildContext context) {
    final destinations = <({IconData icon, String label, VoidCallback? onTap})>[
      if (onStudio != null)
        (icon: Icons.movie_filter_outlined, label: 'Studio', onTap: onStudio),
      if (onReview != null)
        (
          icon: Icons.visibility_off_outlined,
          label: 'Review',
          onTap: onReview
        ),
      if (onLibrary != null)
        (icon: Icons.grid_view_rounded, label: 'Library', onTap: onLibrary),
    ];
    if (destinations.isEmpty) return const SizedBox.shrink();

    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: palette.elevated.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.divider),
      ),
      child: Row(
        children: [
          for (final item in destinations)
            Expanded(
              child: TextButton.icon(
                onPressed: item.onTap,
                icon: Icon(item.icon, size: 18),
                label: Text(item.label),
                style: TextButton.styleFrom(
                  foregroundColor: palette.textPrimary,
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
