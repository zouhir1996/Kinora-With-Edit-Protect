import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:video_player/video_player.dart';

import '../../models/studio_export_options.dart';
import '../../models/studio_media_ref.dart';
import '../../models/studio_zoom.dart';
import '../../services/studio_zoom_math.dart';
import '../../services/video_studio_service.dart';
import '../../theme/app_design.dart';
import '../../theme/app_palette.dart';
import '../../theme/context_extensions.dart';

/// Phase 3B-3 — Guided Zoom with keyframes and live preview.
class VideoZoomStudioScreen extends StatefulWidget {
  VideoZoomStudioScreen({super.key, required AssetEntity video})
      : media = StudioMediaRef.fromAsset(video);

  /// Local-file entry used by debug / visual-QA harnesses only.
  VideoZoomStudioScreen.fromFile({
    super.key,
    required File file,
    String title = 'Sample',
    String id = 'local-zoom',
  }) : media = StudioMediaRef.fromFile(file: file, title: title, id: id);

  final StudioMediaRef media;

  @override
  State<VideoZoomStudioScreen> createState() => _VideoZoomStudioScreenState();
}

class _VideoZoomStudioScreenState extends State<VideoZoomStudioScreen> {
  final _studio = VideoStudioService.instance;

  VideoPlayerController? _controller;
  bool _loading = true;
  String? _error;
  bool _exporting = false;
  String _progress = '';

  final List<StudioZoomSegment> _segments = [];
  String? _selectedSegmentId;
  StudioExportQuality _quality = StudioExportQuality.standard;

  /// Advanced keyframe overrides (merged with segment-derived keys for export).
  final List<StudioZoomKeyframe> _extraKeyframes = [];

  StudioZoomSegment? get _selected {
    final id = _selectedSegmentId;
    if (id == null) return null;
    for (final s in _segments) {
      if (s.id == id) return s;
    }
    return null;
  }

  List<StudioZoomKeyframe> get _effectiveKeyframes {
    final c = _controller;
    if (c == null) return const [];
    final fromSegments = StudioZoomMath.mergeSegmentKeyframes(
      _segments,
      clipDuration: c.value.duration,
    );
    return StudioZoomMath.normalizeKeyframes(
      [...fromSegments, ..._extraKeyframes],
      clipDuration: c.value.duration,
    );
  }

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    try {
      final file = await widget.media.resolveFile();
      if (file == null || !file.existsSync()) {
        setState(() {
          _error = 'Could not load this clip for Guided Zoom.';
          _loading = false;
        });
        return;
      }
      final controller = VideoPlayerController.file(file);
      await controller.initialize();
      if (!mounted) {
        controller.dispose();
        return;
      }
      final duration = controller.value.duration;
      final end = duration > const Duration(seconds: 4)
          ? const Duration(seconds: 4)
          : duration;
      final first = StudioZoomSegment(
        start: Duration.zero,
        end: end,
        peakScale: 2.0,
        centerX: 0.5,
        centerY: 0.5,
        returnToNormal: true,
      );
      setState(() {
        _controller = controller;
        _loading = false;
        _segments.add(first);
        _selectedSegmentId = first.id;
      });
      var lastMsBucket = -1;
      var wasPlaying = controller.value.isPlaying;
      controller.addListener(() {
        if (!mounted) return;
        final bucket = controller.value.position.inMilliseconds ~/ 100;
        final playing = controller.value.isPlaying;
        if (bucket != lastMsBucket || playing != wasPlaying) {
          lastMsBucket = bucket;
          wasPlaying = playing;
          setState(() {});
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    unawaited(_studio.cancelExport());
    _controller?.dispose();
    super.dispose();
  }

  Duration get _total => _controller?.value.duration ?? Duration.zero;

  Size get _videoSize => _controller?.value.size ?? Size.zero;

  double get _maxScale => StudioZoomMath.maxScaleForResolution(
        _videoSize.width.round().clamp(2, 100000),
        _videoSize.height.round().clamp(2, 100000),
      );

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final ms = (d.inMilliseconds.remainder(1000) ~/ 100).toString();
    return '${two(d.inMinutes.remainder(60))}:${two(d.inSeconds.remainder(60))}.$ms';
  }

  void _addSegment() {
    if (_segments.length >= StudioZoomMath.maxSegments) {
      _snack('Maximum ${StudioZoomMath.maxSegments} zoom segments.');
      return;
    }
    final pos = _controller?.value.position ?? Duration.zero;
    var start = pos;
    var end = pos + const Duration(seconds: 3);
    if (end > _total) end = _total;
    if (end - start < const Duration(milliseconds: 500)) {
      start = Duration.zero;
      end = _total < const Duration(seconds: 3)
          ? _total
          : const Duration(seconds: 3);
    }
    final seg = StudioZoomSegment(
      start: start,
      end: end,
      peakScale: 2.0.clamp(1.0, _maxScale),
    );
    setState(() {
      _segments.add(seg);
      _selectedSegmentId = seg.id;
    });
  }

  void _deleteSelected() {
    final id = _selectedSegmentId;
    if (id == null) return;
    setState(() {
      _segments.removeWhere((s) => s.id == id);
      _selectedSegmentId = _segments.isEmpty ? null : _segments.last.id;
    });
  }

  void _updateSelected(StudioZoomSegment Function(StudioZoomSegment) fn) {
    final current = _selected;
    if (current == null) return;
    setState(() {
      final i = _segments.indexWhere((s) => s.id == current.id);
      if (i >= 0) _segments[i] = fn(current);
    });
  }

  void _addKeyframeAtPlayhead() {
    final c = _controller;
    if (c == null) return;
    if (_effectiveKeyframes.length >= StudioZoomMath.maxKeyframes) {
      _snack('Maximum ${StudioZoomMath.maxKeyframes} keyframes.');
      return;
    }
    final sample = StudioZoomMath.sampleAt(
      _effectiveKeyframes,
      c.value.position,
    );
    setState(() {
      _extraKeyframes.add(
        StudioZoomKeyframe(
          time: c.value.position,
          scale: sample.scale.clamp(1.0, _maxScale),
          centerX: sample.centerX,
          centerY: sample.centerY,
          ease: StudioZoomEase.easeInOut,
        ),
      );
    });
  }

  Future<void> _export() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final keys = _effectiveKeyframes;
    if (keys.isEmpty) {
      _snack('Add a zoom segment first.');
      return;
    }
    final file = await widget.media.resolveFile();
    if (file == null) {
      _snack('Source file unavailable.');
      return;
    }

    setState(() {
      _exporting = true;
      _progress = 'Preparing…';
    });
    await c.pause();

    final result = await _studio.exportZoomedClip(
      sourceFile: file,
      sourceWidth: c.value.size.width.round(),
      sourceHeight: c.value.size.height.round(),
      clipDuration: c.value.duration,
      keyframes: keys,
      quality: _quality,
      onProgress: (s) {
        if (mounted) setState(() => _progress = s);
      },
      photosTitle: 'Zoomed ${widget.media.title}',
    );

    if (!mounted) return;
    setState(() {
      _exporting = false;
      _progress = '';
    });

    if (result.cancelled) {
      _snack('Export cancelled.');
      return;
    }
    if (!result.success) {
      _snack(result.error ?? 'Export failed.');
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Export complete'),
        content: Text(
          result.savedToPhotos
              ? 'Zoomed clip saved to Photos. The original was not changed.\n\n'
                  'Segments: ${_segments.length}\n'
                  'Keyframes: ${keys.length}\n'
                  'Quality: ${_quality.label}\n\n'
                  'Note: Zoom magnifies existing pixels — it cannot add detail '
                  'beyond the source recording resolution.'
              : (result.error ?? 'File created; Photos save may have failed.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Guided Zoom'),
        actions: [
          if (_exporting)
            TextButton(
              onPressed: () => unawaited(_studio.cancelExport()),
              child: const Text('Cancel'),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, textAlign: TextAlign.center),
                  ),
                )
              : SafeArea(
                  top: false,
                  child: Column(
                    children: [
                      SizedBox(
                        height: _previewHeight(context),
                        child: _buildPreview(palette),
                      ),
                      Expanded(
                        child: ListView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: EdgeInsets.only(
                            bottom: 20 +
                                MediaQuery.viewInsetsOf(context).bottom,
                          ),
                          children: [
                            _buildToolbar(palette),
                            _buildSegmentList(palette),
                            if (_selected != null) _buildInspector(palette),
                            _buildQuality(palette),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                              child: Text(
                                'Zoom magnifies source pixels up to '
                                '${_maxScale.toStringAsFixed(1)}× on this clip. '
                                'It cannot create extra detail.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _buildExportBar(palette),
                    ],
                  ),
                ),
    );
  }

  double _previewHeight(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    final fraction = h < 720 ? 0.28 : 0.36;
    return (h * fraction).clamp(150.0, 320.0);
  }

  Widget _buildPreview(AppPalette palette) {
    final c = _controller!;
    final sample = StudioZoomMath.sampleAt(
      _effectiveKeyframes,
      c.value.position,
    );

    return Container(
      color: Colors.black,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final videoSize = c.value.size;
          final fitted = applyBoxFit(
            BoxFit.contain,
            videoSize,
            Size(constraints.maxWidth, constraints.maxHeight),
          );
          final renderSize = fitted.destination;
          final offset = Offset(
            (constraints.maxWidth - renderSize.width) / 2,
            (constraints.maxHeight - renderSize.height) / 2,
          );
          final matrix = StudioZoomMath.previewMatrix(
            sample: sample,
            renderSize: renderSize,
          );

          return Stack(
            children: [
              Positioned(
                left: offset.dx,
                top: offset.dy,
                width: renderSize.width,
                height: renderSize.height,
                child: ClipRect(
                  child: Transform(
                    alignment: Alignment.topLeft,
                    transform: matrix,
                    child: SizedBox(
                      width: renderSize.width,
                      height: renderSize.height,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          VideoPlayer(c),
                          if (_selected != null && !_exporting)
                            _CenterHandle(
                              centerX: _selected!.centerX,
                              centerY: _selected!.centerY,
                              renderSize: renderSize,
                              color: palette.accent,
                              onChanged: (cx, cy) {
                                _updateSelected(
                                  (s) => s.copyWith(
                                    centerX: cx.clamp(0.0, 1.0),
                                    centerY: cy.clamp(0.0, 1.0),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                top: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${sample.scale.toStringAsFixed(2)}×',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 8,
                left: 0,
                right: 0,
                child: Center(
                  child: Material(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(24),
                    child: IconButton(
                      onPressed: () {
                        c.value.isPlaying ? c.pause() : c.play();
                        setState(() {});
                      },
                      icon: Icon(
                        c.value.isPlaying ? Icons.pause : Icons.play_arrow,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildToolbar(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ActionChip(
            avatar: Icon(Icons.zoom_in, color: palette.accent, size: 18),
            label: const Text('Add zoom segment'),
            onPressed: _exporting ? null : _addSegment,
          ),
          ActionChip(
            avatar: Icon(Icons.timeline, color: palette.accent, size: 18),
            label: const Text('Keyframe at playhead'),
            onPressed: _exporting ? null : _addKeyframeAtPlayhead,
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentList(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('SEGMENTS', style: AppDesign.sectionLabel(palette.accent)),
          const SizedBox(height: 8),
          if (_segments.isEmpty)
            Text(
              'No zoom segments yet',
              style: TextStyle(color: palette.textSecondary),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _segments.length; i++)
                  ChoiceChip(
                    selected: _segments[i].id == _selectedSegmentId,
                    label: Text(
                      'Z${i + 1} ${_segments[i].peakScale.toStringAsFixed(1)}×',
                    ),
                    selectedColor: palette.accent,
                    labelStyle: TextStyle(
                      color: _segments[i].id == _selectedSegmentId
                          ? Colors.white
                          : palette.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                    onSelected: _exporting
                        ? null
                        : (_) => setState(
                              () => _selectedSegmentId = _segments[i].id,
                            ),
                  ),
              ],
            ),
          if (_extraKeyframes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Extra keyframes: ${_extraKeyframes.length}',
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInspector(AppPalette palette) {
    final s = _selected!;
    final totalMs = _total.inMilliseconds.toDouble().clamp(1, double.infinity);
    final startV = (s.start.inMilliseconds / totalMs).clamp(0.0, 1.0);
    final endV = (s.end.inMilliseconds / totalMs).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(AppDesign.radiusMd),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('SELECTED', style: AppDesign.sectionLabel(palette.accent)),
                const Spacer(),
                IconButton(
                  onPressed: _exporting ? null : _deleteSelected,
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Delete segment',
                ),
              ],
            ),
            Text(
              'Zoom ${s.peakScale.toStringAsFixed(2)}×  '
              '(max ${_maxScale.toStringAsFixed(1)}×)',
              style: TextStyle(color: palette.textSecondary),
            ),
            Slider(
              value: s.peakScale.clamp(1.0, _maxScale),
              min: 1,
              max: _maxScale,
              divisions: ((_maxScale - 1) * 20).round().clamp(1, 60),
              activeColor: palette.accent,
              label: '${s.peakScale.toStringAsFixed(2)}×',
              onChanged: _exporting
                  ? null
                  : (v) => _updateSelected((x) => x.copyWith(peakScale: v)),
            ),
            Text('TIMING  ${_fmt(s.start)} → ${_fmt(s.end)}',
                style: AppDesign.sectionLabel(palette.accent)),
            RangeSlider(
              values: RangeValues(startV, endV),
              min: 0,
              max: 1,
              divisions: _total.inSeconds.clamp(1, 600),
              activeColor: palette.accent,
              labels: RangeLabels(_fmt(s.start), _fmt(s.end)),
              onChanged: _exporting
                  ? null
                  : (v) {
                      final start = Duration(
                        milliseconds: (v.start * totalMs).round(),
                      );
                      final end = Duration(
                        milliseconds: (v.end * totalMs).round(),
                      );
                      if (end.inMilliseconds - start.inMilliseconds < 400) {
                        return;
                      }
                      _updateSelected(
                        (x) => x.copyWith(start: start, end: end),
                      );
                      unawaited(_controller?.seekTo(start));
                    },
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Ease In/Out'),
                  selected: s.easeIn == StudioZoomEase.easeInOut,
                  selectedColor: palette.accent,
                  onSelected: _exporting
                      ? null
                      : (_) => _updateSelected(
                            (x) => x.copyWith(
                              easeIn: StudioZoomEase.easeInOut,
                              easeOut: StudioZoomEase.easeInOut,
                            ),
                          ),
                ),
                ChoiceChip(
                  label: const Text('Linear'),
                  selected: s.easeIn == StudioZoomEase.linear,
                  selectedColor: palette.accent,
                  onSelected: _exporting
                      ? null
                      : (_) => _updateSelected(
                            (x) => x.copyWith(
                              easeIn: StudioZoomEase.linear,
                              easeOut: StudioZoomEase.linear,
                            ),
                          ),
                ),
                FilterChip(
                  label: const Text('Return to 1×'),
                  selected: s.returnToNormal,
                  onSelected: _exporting
                      ? null
                      : (on) => _updateSelected(
                            (x) => x.copyWith(returnToNormal: on),
                          ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Drag the orange handle on preview to set zoom center.',
              style: TextStyle(fontSize: 11, color: palette.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuality(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('QUALITY', style: AppDesign.sectionLabel(palette.accent)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: StudioExportQuality.values.map((q) {
              final selected = _quality == q;
              return ChoiceChip(
                selected: selected,
                label: Text(q.label),
                selectedColor: palette.accent,
                labelStyle: TextStyle(
                  color: selected ? palette.onAccent : palette.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
                onSelected:
                    _exporting ? null : (_) => setState(() => _quality = q),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildExportBar(AppPalette palette) {
    return Material(
      color: palette.card,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_exporting) ...[
                Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.accent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _progress.isEmpty ? 'Working…' : _progress,
                        style: TextStyle(color: palette.textSecondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _exporting ? null : () => unawaited(_export()),
                  icon: const Icon(Icons.file_download_outlined),
                  label: Text(
                    _exporting ? 'Exporting…' : 'Export zoomed clip',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CenterHandle extends StatelessWidget {
  const _CenterHandle({
    required this.centerX,
    required this.centerY,
    required this.renderSize,
    required this.color,
    required this.onChanged,
  });

  final double centerX;
  final double centerY;
  final Size renderSize;
  final Color color;
  final void Function(double cx, double cy) onChanged;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: centerX * renderSize.width - 16,
      top: centerY * renderSize.height - 16,
      child: GestureDetector(
        onPanUpdate: (d) {
          onChanged(
            centerX + d.delta.dx / renderSize.width,
            centerY + d.delta.dy / renderSize.height,
          );
        },
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.9),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const [
              BoxShadow(color: Colors.black38, blurRadius: 4),
            ],
          ),
          child: const Icon(Icons.open_with, size: 16, color: Colors.white),
        ),
      ),
    );
  }
}
