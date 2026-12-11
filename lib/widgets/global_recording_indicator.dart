import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/recording_status_controller.dart';
import '../theme/app_colors.dart';
import '../theme/app_design.dart';

/// Persistent banner shown while recording is active.
///
/// Tap to stamp a capture marker at the current elapsed time. Markers are
/// attached to the newest Photos clip after import.
class GlobalRecordingIndicator extends StatefulWidget {
  const GlobalRecordingIndicator({
    super.key,
    required this.controller,
  });

  final RecordingStatusController controller;

  @override
  State<GlobalRecordingIndicator> createState() =>
      _GlobalRecordingIndicatorState();
}

class _GlobalRecordingIndicatorState extends State<GlobalRecordingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;
  String? _flashLabel;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _pulseAnimation = Tween<double>(begin: 0.45, end: 1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    widget.controller.addListener(_syncPulse);
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant GlobalRecordingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncPulse);
      widget.controller.addListener(_syncPulse);
      _syncPulse();
    }
  }

  void _syncPulse() {
    final active = widget.controller.isActive;
    if (active && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    } else if (!active && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.value = 1;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncPulse);
    _pulseController.dispose();
    super.dispose();
  }

  String _label(RecordingStatusController status) {
    if (_flashLabel != null) return _flashLabel!;
    if (status.statusLabel.isNotEmpty) return status.statusLabel;
    if (status.appOnlyRecording) return 'Recording in-app…';
    if (status.broadcastActive) return 'Capturing clip…';
    return 'Recording…';
  }

  void _onTap() {
    final marker = widget.controller.stampMarker();
    if (marker == null) {
      if (!widget.controller.canStampMarker) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Markers are available once capture has started.'),
          ),
        );
      }
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _flashLabel = 'Marked ${marker.timecode}');
    Future<void>.delayed(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      setState(() => _flashLabel = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final status = widget.controller;
        if (!status.isActive) return const SizedBox.shrink();

        final topPadding = MediaQuery.paddingOf(context).top;
        final label = _label(status);

        return Positioned(
          top: topPadding + 8,
          left: 12,
          right: 12,
          child: Material(
            elevation: 8,
            shadowColor: AppColors.recordRed.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(AppDesign.radiusMd),
            color: Colors.transparent,
            child: InkWell(
              onTap: _onTap,
              borderRadius: BorderRadius.circular(AppDesign.radiusMd),
              child: Ink(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.recordRed,
                      AppColors.ink.withValues(alpha: 0.92),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(AppDesign.radiusMd),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  children: [
                    FadeTransition(
                      opacity: _pulseAnimation,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(AppDesign.radiusXs),
                      ),
                      child: const Text(
                        'REC',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (status.markerCount > 0) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.gold.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${status.markerCount}',
                          style: const TextStyle(
                            color: AppColors.goldSoft,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Icon(
                      Icons.flag_outlined,
                      size: 18,
                      color: Colors.white.withValues(alpha: 0.92),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
