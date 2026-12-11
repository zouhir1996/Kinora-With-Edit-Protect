import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:video_player/video_player.dart';

import '../../models/studio_annotation.dart';
import '../../models/studio_export_options.dart';
import '../../models/studio_media_ref.dart';
import '../../services/ad_service.dart';
import '../../services/studio_annotation_geometry.dart';
import '../../services/video_studio_service.dart';
import '../../theme/app_design.dart';
import '../../theme/app_palette.dart';
import '../../theme/context_extensions.dart';

/// Phase 3B-2 — text & shape annotations with timed overlays.
class VideoAnnotateStudioScreen extends StatefulWidget {
  VideoAnnotateStudioScreen({super.key, required AssetEntity video})
      : media = StudioMediaRef.fromAsset(video);

  /// Local-file entry used by debug / visual-QA harnesses only.
  VideoAnnotateStudioScreen.fromFile({
    super.key,
    required File file,
    String title = 'Sample',
    String id = 'local-annotate',
  }) : media = StudioMediaRef.fromFile(file: file, title: title, id: id);

  final StudioMediaRef media;

  @override
  State<VideoAnnotateStudioScreen> createState() =>
      _VideoAnnotateStudioScreenState();
}

class _VideoAnnotateStudioScreenState extends State<VideoAnnotateStudioScreen> {
  final _studio = VideoStudioService.instance;
  final _textController = TextEditingController();

  VideoPlayerController? _controller;
  bool _loading = true;
  String? _error;
  bool _exporting = false;
  String _progress = '';

  final List<StudioAnnotation> _annotations = [];
  String? _selectedId;
  StudioExportQuality _quality = StudioExportQuality.standard;

  StudioAnnotation? get _selected {
    final id = _selectedId;
    if (id == null) return null;
    for (final a in _annotations) {
      if (a.id == id) return a;
    }
    return null;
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
          _error = 'Could not load this clip for annotation.';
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
      final first = StudioAnnotation.textDefault(controller.value.duration);
      setState(() {
        _controller = controller;
        _loading = false;
        _annotations.add(first);
        _selectedId = first.id;
        _textController.text = first.text;
      });
      var lastMsBucket = -1;
      var wasPlaying = controller.value.isPlaying;
      controller.addListener(() {
        if (!mounted) return;
        // ~10 Hz UI refresh keeps timed overlays responsive without per-frame rebuilds.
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
    _textController.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Duration get _total => _controller?.value.duration ?? Duration.zero;

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final ms = (d.inMilliseconds.remainder(1000) ~/ 100).toString();
    return '${two(d.inMinutes.remainder(60))}:${two(d.inSeconds.remainder(60))}.$ms';
  }

  void _select(String id) {
    StudioAnnotation? match;
    for (final a in _annotations) {
      if (a.id == id) match = a;
    }
    setState(() {
      _selectedId = id;
      if (match != null && match.type == StudioAnnotationType.text) {
        _textController.text = match.text;
      }
    });
  }

  void _updateSelected(StudioAnnotation Function(StudioAnnotation) fn) {
    final current = _selected;
    if (current == null) return;
    setState(() {
      final i = _annotations.indexWhere((a) => a.id == current.id);
      if (i >= 0) _annotations[i] = fn(current);
    });
  }

  void _add(StudioAnnotationType type) {
    final created = StudioAnnotation.shapeDefault(type, _total);
    setState(() {
      _annotations.add(created);
      _selectedId = created.id;
      if (type == StudioAnnotationType.text) {
        _textController.text = created.text;
      }
    });
  }

  void _deleteSelected() {
    final id = _selectedId;
    if (id == null) return;
    setState(() {
      _annotations.removeWhere((a) => a.id == id);
      _selectedId = _annotations.isEmpty ? null : _annotations.last.id;
      final sel = _selected;
      if (sel != null && sel.type == StudioAnnotationType.text) {
        _textController.text = sel.text;
      }
    });
  }

  Future<void> _export() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (_annotations.isEmpty) {
      _snack('Add at least one overlay.');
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

    final result = await _studio.exportAnnotatedClip(
      sourceFile: file,
      sourceWidth: c.value.size.width.round(),
      sourceHeight: c.value.size.height.round(),
      annotations: List<StudioAnnotation>.from(_annotations),
      quality: _quality,
      onProgress: (s) {
        if (mounted) setState(() => _progress = s);
      },
      photosTitle: 'Annotated ${widget.media.title}',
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
              ? 'Annotated clip saved to Photos. The original was not changed.\n\n'
                  'Overlays: ${_annotations.length}\n'
                  'Quality: ${_quality.label}'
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

    // Interstitial only after a successful export (cancel/failure returned
    // above), once the user has seen the result. Fail-open.
    await AdService.instance.interstitial('export_annotated_clip');
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  bool _sameColor(Color a, Color b) => a.toARGB32() == b.toARGB32();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Annotate'),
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
                            _buildToolbar(),
                            _buildLayerList(palette),
                            if (_selected != null) _buildInspector(palette),
                            _buildQuality(palette),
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
    final pos = c.value.position;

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

          return Stack(
            children: [
              Positioned(
                left: offset.dx,
                top: offset.dy,
                width: renderSize.width,
                height: renderSize.height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    VideoPlayer(c),
                    for (final a in _annotations)
                      if (a.visibleAt(pos))
                        _AnnotationLayer(
                          annotation: a,
                          selected: a.id == _selectedId,
                          renderSize: renderSize,
                          enabled: !_exporting,
                          onSelect: () => _select(a.id),
                          onChanged: (next) {
                            setState(() {
                              final i = _annotations
                                  .indexWhere((x) => x.id == next.id);
                              if (i >= 0) _annotations[i] = next;
                              _selectedId = next.id;
                            });
                          },
                        ),
                  ],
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

  Widget _buildToolbar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _ToolBtn(
            icon: Icons.title,
            label: 'Text',
            onTap: _exporting ? null : () => _add(StudioAnnotationType.text),
          ),
          _ToolBtn(
            icon: Icons.arrow_right_alt,
            label: 'Arrow',
            onTap: _exporting ? null : () => _add(StudioAnnotationType.arrow),
          ),
          _ToolBtn(
            icon: Icons.crop_square,
            label: 'Rect',
            onTap:
                _exporting ? null : () => _add(StudioAnnotationType.rectangle),
          ),
          _ToolBtn(
            icon: Icons.circle_outlined,
            label: 'Circle',
            onTap: _exporting ? null : () => _add(StudioAnnotationType.circle),
          ),
          _ToolBtn(
            icon: Icons.highlight,
            label: 'Highlight',
            onTap:
                _exporting ? null : () => _add(StudioAnnotationType.highlight),
          ),
        ],
      ),
    );
  }

  Widget _buildLayerList(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('LAYERS', style: AppDesign.sectionLabel(palette.accent)),
          const SizedBox(height: 8),
          if (_annotations.isEmpty)
            Text('No overlays yet', style: TextStyle(color: palette.textSecondary))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _annotations.map((a) {
                final selected = a.id == _selectedId;
                return ChoiceChip(
                  selected: selected,
                  label: Text(_layerLabel(a)),
                  selectedColor: palette.accent,
                  labelStyle: TextStyle(
                    color: selected ? palette.onAccent : palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  onSelected: _exporting ? null : (_) => _select(a.id),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  String _layerLabel(StudioAnnotation a) {
    return switch (a.type) {
      StudioAnnotationType.text =>
        a.text.trim().isEmpty ? 'Text' : a.text.trim(),
      StudioAnnotationType.arrow => 'Arrow',
      StudioAnnotationType.rectangle => 'Rect',
      StudioAnnotationType.circle => 'Circle',
      StudioAnnotationType.highlight => 'Highlight',
    };
  }

  Widget _buildInspector(AppPalette palette) {
    final a = _selected!;
    final totalMs = _total.inMilliseconds.toDouble().clamp(1, double.infinity);
    final startV = (a.start.inMilliseconds / totalMs).clamp(0.0, 1.0);
    final endV = (a.end.inMilliseconds / totalMs).clamp(0.0, 1.0);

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
                  tooltip: 'Delete overlay',
                ),
              ],
            ),
            if (a.type == StudioAnnotationType.text) ...[
              TextField(
                enabled: !_exporting,
                controller: _textController,
                scrollPadding: const EdgeInsets.only(bottom: 120),
                decoration: const InputDecoration(
                  labelText: 'Text',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) => _updateSelected((x) => x.copyWith(text: v)),
              ),
              const SizedBox(height: 8),
              Text('Size', style: TextStyle(color: palette.textSecondary)),
              Slider(
                value: a.fontSizeNorm.clamp(0.02, 0.12),
                min: 0.02,
                max: 0.12,
                activeColor: palette.accent,
                onChanged: _exporting
                    ? null
                    : (v) =>
                        _updateSelected((x) => x.copyWith(fontSizeNorm: v)),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final align in StudioTextAlign.values)
                    ChoiceChip(
                      label: Text(align.name),
                      selected: a.align == align,
                      selectedColor: palette.accent,
                      onSelected: _exporting
                          ? null
                          : (_) =>
                              _updateSelected((x) => x.copyWith(align: align)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final color in _paletteColors)
                    GestureDetector(
                      onTap: _exporting
                          ? null
                          : () =>
                              _updateSelected((x) => x.copyWith(color: color)),
                      child: CircleAvatar(
                        radius: 12,
                        backgroundColor: color,
                        child: _sameColor(a.color, color)
                            ? Icon(
                                Icons.check,
                                size: 14,
                                color: color.computeLuminance() > 0.5
                                    ? Colors.black
                                    : Colors.white,
                              )
                            : null,
                      ),
                    ),
                  FilterChip(
                    label: const Text('Background'),
                    selected: a.backgroundColor != null,
                    onSelected: _exporting
                        ? null
                        : (on) => _updateSelected(
                              (x) => on
                                  ? x.copyWith(
                                      backgroundColor: const Color(0x99000000),
                                    )
                                  : x.copyWith(clearBackground: true),
                            ),
                  ),
                  FilterChip(
                    label: const Text('Outline'),
                    selected: a.outlineWidthNorm > 0.001,
                    onSelected: _exporting
                        ? null
                        : (on) => _updateSelected(
                              (x) => x.copyWith(
                                outlineWidthNorm: on ? 0.003 : 0,
                              ),
                            ),
                  ),
                ],
              ),
            ] else ...[
              Text('Color', style: TextStyle(color: palette.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final color in _shapeColors)
                    GestureDetector(
                      onTap: _exporting
                          ? null
                          : () =>
                              _updateSelected((x) => x.copyWith(color: color)),
                      child: CircleAvatar(
                        radius: 12,
                        backgroundColor: color.withValues(alpha: 1),
                        child: _sameColor(a.color, color)
                            ? const Icon(Icons.check, size: 14)
                            : null,
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Text(
              'TIMING  ${_fmt(a.start)} → ${_fmt(a.end)}',
              style: AppDesign.sectionLabel(palette.accent),
            ),
            RangeSlider(
              values: RangeValues(startV, endV),
              min: 0,
              max: 1,
              divisions: _total.inSeconds.clamp(1, 600),
              activeColor: palette.accent,
              labels: RangeLabels(_fmt(a.start), _fmt(a.end)),
              onChanged: _exporting
                  ? null
                  : (v) {
                      final start = Duration(
                        milliseconds: (v.start * totalMs).round(),
                      );
                      final end = Duration(
                        milliseconds: (v.end * totalMs).round(),
                      );
                      _updateSelected(
                        (x) => StudioAnnotationGeometry.clampTiming(
                          x,
                          start: start,
                          end: end,
                          clipDuration: _total,
                        ),
                      );
                      unawaited(_controller?.seekTo(start));
                    },
            ),
            Text(
              'Drag on preview to move · corner handle to resize',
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
                    _exporting ? 'Exporting…' : 'Export annotated clip',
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

const _paletteColors = <Color>[
  Color(0xFFFFFFFF),
  Color(0xFFFC7603),
  Color(0xFFFFEB3B),
  Color(0xFF4CAF50),
  Color(0xFF2196F3),
  Color(0xFFE91E63),
  Color(0xFF000000),
];

const _shapeColors = <Color>[
  Color(0xFFFC7603),
  Color(0xFFFFFFFF),
  Color(0xFFE53935),
  Color(0xFF2196F3),
  Color(0xFF4CAF50),
  Color(0x66FFEB3B),
];

class _ToolBtn extends StatelessWidget {
  const _ToolBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ActionChip(
      avatar: Icon(icon, size: 18, color: palette.accent),
      label: Text(label),
      onPressed: onTap,
    );
  }
}

class _AnnotationLayer extends StatelessWidget {
  const _AnnotationLayer({
    required this.annotation,
    required this.selected,
    required this.renderSize,
    required this.enabled,
    required this.onSelect,
    required this.onChanged,
  });

  final StudioAnnotation annotation;
  final bool selected;
  final Size renderSize;
  final bool enabled;
  final VoidCallback onSelect;
  final ValueChanged<StudioAnnotation> onChanged;

  @override
  Widget build(BuildContext context) {
    if (annotation.type == StudioAnnotationType.arrow) {
      return _ArrowHandle(
        annotation: annotation,
        selected: selected,
        renderSize: renderSize,
        enabled: enabled,
        onSelect: onSelect,
        onChanged: onChanged,
      );
    }

    return Positioned(
      left: annotation.left * renderSize.width,
      top: annotation.top * renderSize.height,
      width: annotation.width * renderSize.width,
      height: annotation.height * renderSize.height,
      child: GestureDetector(
        onTap: onSelect,
        onPanUpdate: !enabled
            ? null
            : (details) {
                onSelect();
                onChanged(
                  StudioAnnotationGeometry.clampBox(
                    annotation,
                    left: annotation.left + details.delta.dx / renderSize.width,
                    top: annotation.top + details.delta.dy / renderSize.height,
                    width: annotation.width,
                    height: annotation.height,
                  ),
                );
              },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: _PreviewContent(
                  annotation: annotation,
                  selected: selected,
                  videoRenderHeight: renderSize.height,
                ),
              ),
            ),
            if (selected && enabled)
              Positioned(
                right: -8,
                bottom: -8,
                child: GestureDetector(
                  onPanUpdate: (details) {
                    onChanged(
                      StudioAnnotationGeometry.clampBox(
                        annotation,
                        left: annotation.left,
                        top: annotation.top,
                        width: annotation.width +
                            details.delta.dx / renderSize.width,
                        height: annotation.height +
                            details.delta.dy / renderSize.height,
                      ),
                    );
                  },
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: context.palette.accent,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ArrowHandle extends StatelessWidget {
  const _ArrowHandle({
    required this.annotation,
    required this.selected,
    required this.renderSize,
    required this.enabled,
    required this.onSelect,
    required this.onChanged,
  });

  final StudioAnnotation annotation;
  final bool selected;
  final Size renderSize;
  final bool enabled;
  final VoidCallback onSelect;
  final ValueChanged<StudioAnnotation> onChanged;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: CustomPaint(
        painter: _ArrowPainter(annotation: annotation, selected: selected),
        child: Stack(
          children: [
            Positioned(
              left: annotation.left * renderSize.width - 12,
              top: annotation.top * renderSize.height - 12,
              child: _Endpoint(
                enabled: enabled,
                color: context.palette.accent,
                onSelect: onSelect,
                onDrag: (dx, dy) {
                  onChanged(
                    StudioAnnotationGeometry.clampArrow(
                      annotation,
                      x1: annotation.left + dx / renderSize.width,
                      y1: annotation.top + dy / renderSize.height,
                      x2: annotation.x2,
                      y2: annotation.y2,
                    ),
                  );
                },
              ),
            ),
            Positioned(
              left: annotation.x2 * renderSize.width - 12,
              top: annotation.y2 * renderSize.height - 12,
              child: _Endpoint(
                enabled: enabled,
                color: context.palette.accent,
                onSelect: onSelect,
                onDrag: (dx, dy) {
                  onChanged(
                    StudioAnnotationGeometry.clampArrow(
                      annotation,
                      x1: annotation.left,
                      y1: annotation.top,
                      x2: annotation.x2 + dx / renderSize.width,
                      y2: annotation.y2 + dy / renderSize.height,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Endpoint extends StatelessWidget {
  const _Endpoint({
    required this.enabled,
    required this.color,
    required this.onSelect,
    required this.onDrag,
  });

  final bool enabled;
  final Color color;
  final VoidCallback onSelect;
  final void Function(double dx, double dy) onDrag;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onSelect,
      onPanUpdate: enabled
          ? (d) {
              onSelect();
              onDrag(d.delta.dx, d.delta.dy);
            }
          : null,
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
      ),
    );
  }
}

class _PreviewContent extends StatelessWidget {
  const _PreviewContent({
    required this.annotation,
    required this.selected,
    required this.videoRenderHeight,
  });

  final StudioAnnotation annotation;
  final bool selected;
  final double videoRenderHeight;

  @override
  Widget build(BuildContext context) {
    final fontSize = StudioAnnotationGeometry.fontSizePx(
      annotation,
      videoRenderHeight,
    );
    return CustomPaint(
      painter: _ShapePreviewPainter(
        annotation: annotation,
        selected: selected,
      ),
      child: annotation.type == StudioAnnotationType.text
          ? Padding(
              padding: const EdgeInsets.all(6),
              child: Align(
                alignment: switch (annotation.align) {
                  StudioTextAlign.left => Alignment.centerLeft,
                  StudioTextAlign.center => Alignment.center,
                  StudioTextAlign.right => Alignment.centerRight,
                },
                child: Container(
                  padding: annotation.backgroundColor != null
                      ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
                      : EdgeInsets.zero,
                  decoration: annotation.backgroundColor != null
                      ? BoxDecoration(
                          color: annotation.backgroundColor,
                          borderRadius: BorderRadius.circular(6),
                        )
                      : null,
                  child: Text(
                    annotation.text,
                    textAlign:
                        StudioAnnotationGeometry.textAlign(annotation.align),
                    style: TextStyle(
                      fontFamily: '.SF UI Text',
                      color: annotation.color,
                      fontWeight: annotation.fontWeight,
                      fontSize: fontSize,
                      shadows: annotation.outlineWidthNorm > 0.001
                          ? [
                              Shadow(
                                color: annotation.outlineColor,
                                blurRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                  ),
                ),
              ),
            )
          : null,
    );
  }
}

class _ShapePreviewPainter extends CustomPainter {
  _ShapePreviewPainter({required this.annotation, required this.selected});

  final StudioAnnotation annotation;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final selPaint = Paint()
      ..color = const Color(0xFFFC7603)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    switch (annotation.type) {
      case StudioAnnotationType.highlight:
        canvas.drawRRect(
          RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)),
          Paint()..color = annotation.color,
        );
      case StudioAnnotationType.rectangle:
        canvas.drawRRect(
          RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)),
          Paint()
            ..color = annotation.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
      case StudioAnnotationType.circle:
        canvas.drawOval(
          Offset.zero & size,
          Paint()
            ..color = annotation.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
      case StudioAnnotationType.text:
      case StudioAnnotationType.arrow:
        break;
    }

    if (selected) {
      canvas.drawRect(Offset.zero & size, selPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ShapePreviewPainter oldDelegate) =>
      oldDelegate.annotation.id != annotation.id ||
      oldDelegate.annotation.color != annotation.color ||
      oldDelegate.annotation.type != annotation.type ||
      oldDelegate.selected != selected;
}

class _ArrowPainter extends CustomPainter {
  _ArrowPainter({required this.annotation, required this.selected});

  final StudioAnnotation annotation;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final p1 = Offset(
      annotation.left * size.width,
      annotation.top * size.height,
    );
    final p2 = Offset(
      annotation.x2 * size.width,
      annotation.y2 * size.height,
    );
    final paint = Paint()
      ..color = annotation.color
      ..strokeWidth = selected ? 4 : 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(p1, p2, paint);

    final angle = math.atan2(p2.dy - p1.dy, p2.dx - p1.dx);
    const head = 16.0;
    final path = Path()
      ..moveTo(p2.dx, p2.dy)
      ..lineTo(
        p2.dx - head * math.cos(angle - math.pi / 6),
        p2.dy - head * math.sin(angle - math.pi / 6),
      )
      ..moveTo(p2.dx, p2.dy)
      ..lineTo(
        p2.dx - head * math.cos(angle + math.pi / 6),
        p2.dy - head * math.sin(angle + math.pi / 6),
      );
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter oldDelegate) =>
      oldDelegate.annotation.id != annotation.id ||
      oldDelegate.annotation.left != annotation.left ||
      oldDelegate.annotation.top != annotation.top ||
      oldDelegate.annotation.x2 != annotation.x2 ||
      oldDelegate.annotation.y2 != annotation.y2 ||
      oldDelegate.selected != selected;
}
