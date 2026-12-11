import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../models/studio_export_options.dart';
import '../../models/studio_media_ref.dart';
import '../../models/studio_merge_clip.dart';
import '../../services/ad_service.dart';
import '../../services/studio_merge_filters.dart';
import '../../services/video_studio_service.dart';
import '../../theme/app_design.dart';
import '../../theme/app_palette.dart';
import '../../theme/context_extensions.dart';

/// Phase 3B-1 — multi-clip merge with drag reorder. Non-destructive export.
class VideoMergeStudioScreen extends StatefulWidget {
  const VideoMergeStudioScreen({
    super.key,
    required this.libraryVideos,
    this.initialSelection = const [],
    this.initialMediaSelection = const [],
  });

  /// Debug / visual-QA: preloaded local files (no Photos library required).
  factory VideoMergeStudioScreen.fromMedia({
    Key? key,
    required List<StudioMediaRef> clips,
  }) {
    return VideoMergeStudioScreen(
      key: key,
      libraryVideos: const [],
      initialMediaSelection: clips,
    );
  }

  final List<AssetEntity> libraryVideos;
  final List<AssetEntity> initialSelection;
  final List<StudioMediaRef> initialMediaSelection;

  @override
  State<VideoMergeStudioScreen> createState() => _VideoMergeStudioScreenState();
}

class _VideoMergeStudioScreenState extends State<VideoMergeStudioScreen> {
  final _studio = VideoStudioService.instance;
  late List<StudioMergeClip> _clips;
  StudioExportQuality _quality = StudioExportQuality.standard;
  bool _exporting = false;
  String _progress = '';

  @override
  void initState() {
    super.initState();
    if (widget.initialMediaSelection.isNotEmpty) {
      _clips = widget.initialMediaSelection
          .map(StudioMergeClip.fromMedia)
          .toList();
    } else {
      final seed = widget.initialSelection.isNotEmpty
          ? widget.initialSelection
          : <AssetEntity>[];
      _clips = seed.map(StudioMergeClip.fromAsset).toList();
    }
  }

  @override
  void dispose() {
    unawaited(_studio.cancelExport());
    super.dispose();
  }

  Duration get _totalDuration =>
      StudioMergeFilters.totalDuration(_clips.map((c) => c.duration));

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:${two(d.inMinutes.remainder(60))}:${two(d.inSeconds.remainder(60))}';
    }
    return '${d.inMinutes}:${two(d.inSeconds.remainder(60))}';
  }

  Future<void> _addClips() async {
    final selectedIds = _clips.map((c) => c.id).toSet();
    final picked = await showModalBottomSheet<List<AssetEntity>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _ClipPickerSheet(
        videos: widget.libraryVideos,
        alreadySelectedIds: selectedIds,
      ),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    setState(() {
      for (final asset in picked) {
        if (_clips.any((c) => c.id == asset.id)) continue;
        _clips.add(StudioMergeClip.fromAsset(asset));
      }
    });
  }

  void _removeAt(int index) {
    setState(() => _clips.removeAt(index));
  }

  void _reorder(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) newIndex -= 1;
      final item = _clips.removeAt(oldIndex);
      _clips.insert(newIndex, item);
    });
  }

  Future<void> _export() async {
    if (_clips.length < 2) {
      _snack('Add at least two clips to merge.');
      return;
    }

    setState(() {
      _exporting = true;
      _progress = 'Preparing…';
    });

    final sources = <StudioMergeSource>[];
    for (final clip in _clips) {
      final file = await clip.media.resolveFile();
      if (file == null || !file.existsSync()) {
        if (!mounted) return;
        setState(() {
          _exporting = false;
          _progress = '';
        });
        _snack('Could not load “${clip.title}”.');
        return;
      }
      var width = clip.width;
      var height = clip.height;
      if (width <= 0 || height <= 0) {
        width = mathMax(fileStatFallbackWidth(clip), 2);
        height = mathMax(fileStatFallbackHeight(clip), 2);
      }
      sources.add(
        StudioMergeSource(
          id: clip.id,
          file: file,
          width: width,
          height: height,
          duration: clip.duration,
        ),
      );
    }

    final result = await _studio.exportMergedClips(
      sources: sources,
      quality: _quality,
      onProgress: (status) {
        if (mounted) setState(() => _progress = status);
      },
      photosTitle: 'Merged Clip',
    );

    if (!mounted) return;
    setState(() {
      _exporting = false;
      _progress = '';
    });

    if (result.cancelled) {
      _snack('Merge cancelled.');
      return;
    }
    if (!result.success) {
      _snack(result.error ?? 'Merge failed.');
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Merge complete'),
        content: Text(
          result.savedToPhotos
              ? 'Merged clip saved to Photos. Original clips were not changed.\n\n'
                  'Clips: ${_clips.length}\n'
                  'Approx. duration: ${_fmt(_totalDuration)}\n'
                  'Quality: ${_quality.label}'
              : (result.error ??
                  'Merged file created. Photos save may have failed.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );

    // Interstitial only after a successful merge (cancel/failure returned
    // above), once the user has seen the result. Fail-open.
    await AdService.instance.interstitial('export_merged_clip');
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final media = MediaQuery.of(context);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Merge Clips'),
        actions: [
          if (_exporting)
            TextButton(
              onPressed: () => unawaited(_studio.cancelExport()),
              child: const Text('Cancel'),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.only(
                      bottom: 20 + media.viewInsets.bottom,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSummary(palette),
                          _buildTimeline(palette),
                          _buildQuality(palette),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            _buildExportBar(palette),
          ],
        ),
      ),
    );
  }

  Widget _buildSummary(AppPalette palette) {
    final canvasHint = _clips.isEmpty
        ? 'Add clips to build a timeline'
        : 'Canvas follows first clip · Fit-pad others · originals kept';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('TIMELINE', style: AppDesign.sectionLabel(palette.accent)),
          const SizedBox(height: 6),
          Text(
            _clips.isEmpty
                ? 'No clips yet'
                : '${_clips.length} clip${_clips.length == 1 ? '' : 's'} · ${_fmt(_totalDuration)} total',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            canvasHint,
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _exporting ? null : () => unawaited(_addClips()),
              icon: const Icon(Icons.playlist_add),
              label: const Text('Add clips'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeline(AppPalette palette) {
    if (_clips.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(AppDesign.radiusMd),
          ),
          child: Text(
            'Select two or more recordings, then drag to reorder before exporting.',
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.textSecondary),
          ),
        ),
      );
    }

    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: _clips.length,
      onReorder: _exporting
          ? (int oldIndex, int newIndex) {}
          : _reorder,
      proxyDecorator: (child, index, animation) {
        return Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(AppDesign.radiusSm),
          child: child,
        );
      },
      itemBuilder: (context, index) {
        final clip = _clips[index];
        return _MergeClipTile(
          key: ValueKey(clip.id),
          index: index,
          clip: clip,
          durationLabel: _fmt(clip.duration),
          enabled: !_exporting,
          onRemove: () => _removeAt(index),
        );
      },
    );
  }

  Widget _buildQuality(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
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
      elevation: 8,
      color: palette.card,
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
                  icon: const Icon(Icons.merge_type_rounded),
                  label: Text(
                    _exporting ? 'Merging…' : 'Export merged clip',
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

int mathMax(int a, int b) => a > b ? a : b;

int fileStatFallbackWidth(StudioMergeClip clip) =>
    clip.width > 0 ? clip.width : 1080;

int fileStatFallbackHeight(StudioMergeClip clip) =>
    clip.height > 0 ? clip.height : 1920;

class _MergeClipTile extends StatelessWidget {
  const _MergeClipTile({
    super.key,
    required this.index,
    required this.clip,
    required this.durationLabel,
    required this.enabled,
    required this.onRemove,
  });

  final int index;
  final StudioMergeClip clip;
  final String durationLabel;
  final bool enabled;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Material(
        color: palette.card,
        borderRadius: BorderRadius.circular(AppDesign.radiusSm),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ReorderableDragStartListener(
                index: index,
                enabled: enabled,
                child: Icon(Icons.drag_handle, color: palette.textSecondary),
              ),
              const SizedBox(width: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: _Thumb(media: clip.media),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${index + 1}. ${clip.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$durationLabel · ${clip.width}×${clip.height}',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: enabled ? onRemove : null,
                icon: const Icon(Icons.close),
                tooltip: 'Remove',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatefulWidget {
  const _Thumb({required this.media});

  final StudioMediaRef media;

  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final data = await widget.media.thumbnailBytes(size: 120);
    if (!mounted) return;
    setState(() => _bytes = data);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (_bytes == null) {
      return ColoredBox(color: palette.elevated);
    }
    return Image.memory(_bytes!, fit: BoxFit.cover);
  }
}

class _ClipPickerSheet extends StatefulWidget {
  const _ClipPickerSheet({
    required this.videos,
    required this.alreadySelectedIds,
  });

  final List<AssetEntity> videos;
  final Set<String> alreadySelectedIds;

  @override
  State<_ClipPickerSheet> createState() => _ClipPickerSheetState();
}

class _ClipPickerSheetState extends State<_ClipPickerSheet> {
  late final Set<String> _picked;

  @override
  void initState() {
    super.initState();
    _picked = {};
  }

  String _fmtSeconds(int seconds) {
    final d = Duration(seconds: seconds < 0 ? 0 : seconds);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.inMinutes}:${two(d.inSeconds.remainder(60))}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final height = MediaQuery.sizeOf(context).height * 0.72;

    return SafeArea(
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Add clips',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _picked.isEmpty
                        ? null
                        : () {
                            final assets = widget.videos
                                .where((v) => _picked.contains(v.id))
                                .toList();
                            Navigator.pop(context, assets);
                          },
                    child: Text('Add (${_picked.length})'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: widget.videos.length,
                itemBuilder: (context, index) {
                  final video = widget.videos[index];
                  final already = widget.alreadySelectedIds.contains(video.id);
                  final selected = _picked.contains(video.id);
                  return CheckboxListTile(
                    value: already ? true : selected,
                    onChanged: already
                        ? null
                        : (value) {
                            setState(() {
                              if (value == true) {
                                _picked.add(video.id);
                              } else {
                                _picked.remove(video.id);
                              }
                            });
                          },
                    secondary: SizedBox(
                      width: 48,
                      height: 48,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: _Thumb(media: StudioMediaRef.fromAsset(video)),
                      ),
                    ),
                    title: Text(
                      video.title ?? 'Recording',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      already
                          ? 'Already in timeline · ${_fmtSeconds(video.duration)}'
                          : _fmtSeconds(video.duration),
                    ),
                    activeColor: palette.accent,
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
