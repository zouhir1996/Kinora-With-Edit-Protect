import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:video_player/video_player.dart';

import '../../models/studio_export_options.dart';
import '../../models/studio_media_ref.dart';
import '../../services/ad_service.dart';
import '../../services/video_studio_service.dart';
import '../../theme/app_design.dart';
import '../../theme/app_palette.dart';
import '../../theme/context_extensions.dart';

class VideoStudioScreen extends StatefulWidget {
  VideoStudioScreen({super.key, required AssetEntity video})
      : media = StudioMediaRef.fromAsset(video);

  /// Local-file entry used by debug / visual-QA harnesses only.
  VideoStudioScreen.fromFile({
    super.key,
    required File file,
    String title = 'Sample',
    String id = 'local-trim',
  }) : media = StudioMediaRef.fromFile(file: file, title: title, id: id);

  final StudioMediaRef media;

  @override
  State<VideoStudioScreen> createState() => _VideoStudioScreenState();
}

class _VideoStudioScreenState extends State<VideoStudioScreen> {
  final _studio = VideoStudioService.instance;

  VideoPlayerController? _controller;
  bool _loading = true;
  String? _error;
  bool _exporting = false;

  Duration _start = Duration.zero;
  Duration _end = Duration.zero;
  Duration _total = Duration.zero;

  StudioAspectPreset _aspect = StudioAspectPreset.original;
  StudioFitMode _fitMode = StudioFitMode.fit;
  StudioExportQuality _quality = StudioExportQuality.standard;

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
          _error = 'Could not load this clip for editing.';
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

      final total = controller.value.duration;
      setState(() {
        _controller = controller;
        _total = total;
        _start = Duration.zero;
        _end = total;
        _loading = false;
      });
      var lastSecond = -1;
      var wasPlaying = controller.value.isPlaying;
      controller.addListener(() {
        if (!mounted) return;
        final second = controller.value.position.inSeconds;
        final playing = controller.value.isPlaying;
        if (second != lastSecond || playing != wasPlaying) {
          lastSecond = second;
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

  Duration get _selection =>
      Duration(milliseconds: (_end.inMilliseconds - _start.inMilliseconds).clamp(0, 1 << 30));

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final ms = (d.inMilliseconds.remainder(1000) ~/ 100).toString();
    if (d.inHours > 0) {
      return '${d.inHours}:$m:$s';
    }
    return '$m:$s.$ms';
  }

  Future<void> _seek(Duration position) async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    await c.seekTo(position);
  }

  Future<void> _onRangeChanged(RangeValues values) async {
    if (_total.inMilliseconds <= 0) return;
    final start = Duration(
      milliseconds: (values.start * _total.inMilliseconds).round(),
    );
    final end = Duration(
      milliseconds: (values.end * _total.inMilliseconds).round(),
    );
    setState(() {
      _start = start;
      _end = end;
    });
    final pos = _controller?.value.position ?? Duration.zero;
    if (pos < start || pos > end) {
      await _seek(start);
    }
  }

  Future<void> _export() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final file = await widget.media.resolveFile();
    if (file == null) {
      _snack('Source file unavailable.');
      return;
    }

    setState(() => _exporting = true);
    await c.pause();

    final options = StudioExportOptions(
      aspect: _aspect,
      fitMode: _fitMode,
      quality: _quality,
      start: _start,
      end: _end,
    );

    final result = await _studio.exportEditedClip(
      sourceFile: file,
      sourceWidth: c.value.size.width.round(),
      sourceHeight: c.value.size.height.round(),
      options: options,
      photosTitle: 'Edited ${widget.media.title}',
    );

    if (!mounted) return;
    setState(() => _exporting = false);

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
              ? 'Edited clip saved to Photos. The original recording was not changed.\n\n'
                  'Selection: ${_fmt(_selection)}\n'
                  'Aspect: ${_aspect.label} · ${_fitMode.label}\n'
                  'Quality: ${_quality.label}'
              : (result.error ??
                  'Edited file created. Photos save may have failed.'),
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
    await AdService.instance.interstitial('export_edited_clip');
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
        title: const Text('Video Studio'),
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
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_error!, textAlign: TextAlign.center),
                ))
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
                            bottom: 28 +
                                MediaQuery.viewInsetsOf(context).bottom,
                          ),
                          children: [
                            _buildTrimPanel(palette),
                            _buildPresets(palette),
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
    final fraction = h < 720 ? 0.26 : 0.34;
    return (h * fraction).clamp(140.0, 300.0);
  }

  Widget _buildPreview(AppPalette palette) {
    final c = _controller!;
    final aspect = _aspect.aspectRatio ?? c.value.aspectRatio;

    return Container(
      width: double.infinity,
      color: Colors.black,
      child: Center(
        child: AspectRatio(
          aspectRatio: aspect <= 0 ? c.value.aspectRatio : aspect,
          child: Stack(
            alignment: Alignment.center,
            children: [
              FittedBox(
                fit: _fitMode == StudioFitMode.fill
                    ? BoxFit.cover
                    : BoxFit.contain,
                child: SizedBox(
                  width: c.value.size.width,
                  height: c.value.size.height,
                  child: VideoPlayer(c),
                ),
              ),
              if (_aspect != StudioAspectPreset.original)
                IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: palette.accent.withValues(alpha: 0.85),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              Positioned(
                bottom: 12,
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrimPanel(AppPalette palette) {
    final totalMs = _total.inMilliseconds.toDouble().clamp(1, double.infinity);
    final startV = (_start.inMilliseconds / totalMs).clamp(0.0, 1.0);
    final endV = (_end.inMilliseconds / totalMs).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      color: palette.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'TRIM',
                style: AppDesign.sectionLabel(palette.accent),
              ),
              const Spacer(),
              Text(
                'Selected ${_fmt(_selection)}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Start ${_fmt(_start)}  ·  End ${_fmt(_end)}  ·  Original kept',
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          RangeSlider(
            values: RangeValues(startV, endV),
            min: 0,
            max: 1,
            divisions: _total.inSeconds.clamp(1, 600),
            labels: RangeLabels(_fmt(_start), _fmt(_end)),
            activeColor: palette.accent,
            onChanged: _exporting
                ? null
                : (v) => unawaited(_onRangeChanged(v)),
            onChangeEnd: (v) => unawaited(_seek(
              Duration(milliseconds: (v.start * totalMs).round()),
            )),
          ),
        ],
      ),
    );
  }

  Widget _buildPresets(AppPalette palette) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ASPECT', style: AppDesign.sectionLabel(palette.accent)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: StudioAspectPreset.values.map((p) {
              final selected = _aspect == p;
              return ChoiceChip(
                selected: selected,
                label: Text(p.label),
                avatar: Icon(p.icon, size: 16),
                selectedColor: palette.accent,
                labelStyle: TextStyle(
                  color: selected ? palette.onAccent : palette.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
                onSelected:
                    _exporting ? null : (_) => setState(() => _aspect = p),
              );
            }).toList(),
          ),
          if (_aspect != StudioAspectPreset.original) ...[
            const SizedBox(height: 12),
            Text('FRAME', style: AppDesign.sectionLabel(palette.accent)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _ModeCard(
                    title: StudioFitMode.fit.label,
                    subtitle: StudioFitMode.fit.subtitle,
                    selected: _fitMode == StudioFitMode.fit,
                    onTap: _exporting
                        ? null
                        : () => setState(() => _fitMode = StudioFitMode.fit),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ModeCard(
                    title: StudioFitMode.fill.label,
                    subtitle: StudioFitMode.fill.subtitle,
                    selected: _fitMode == StudioFitMode.fill,
                    onTap: _exporting
                        ? null
                        : () => setState(() => _fitMode = StudioFitMode.fill),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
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
          const SizedBox(height: 8),
          Text(
            _aspect == StudioAspectPreset.original
                ? 'Fit/Fill apply when an aspect preset is selected. Fill may crop edges.'
                : (_fitMode == StudioFitMode.fit
                    ? 'Fit pads with black bars — no cropping.'
                    : 'Fill crops edges to fill the frame.'),
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          // Extra scroll room so the last helper line clears the export bar.
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildExportBar(AppPalette palette) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          children: [
            if (_exporting)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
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
                        'Exporting… originals stay untouched',
                        style: TextStyle(color: palette.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _exporting ? null : () => unawaited(_export()),
                icon: const Icon(Icons.file_download_outlined),
                label: Text(
                  _exporting ? 'Working…' : 'Export edited clip',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: selected ? palette.accent : palette.card,
      borderRadius: BorderRadius.circular(AppDesign.radiusSm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDesign.radiusSm),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: selected ? palette.onAccent : palette.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.3,
                  color: selected
                      ? Colors.white.withValues(alpha: 0.9)
                      : palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
