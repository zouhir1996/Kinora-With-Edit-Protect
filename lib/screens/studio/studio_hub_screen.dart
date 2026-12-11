import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../services/ad_service.dart';
import '../../services/photos_permission_service.dart';
import '../../services/video_library_service.dart';
import '../../shared/widgets/studio_masthead.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_design.dart';
import '../../theme/context_extensions.dart';
import '../privacy/privacy_screen.dart';
import '../privacy/protect_clip_picker_screen.dart';
import 'video_annotate_studio_screen.dart';
import 'video_merge_studio_screen.dart';
import 'video_studio_screen.dart';
import 'video_zoom_studio_screen.dart';

/// Studio workbench — pick a tool, choose a clip, export to Photos.
class StudioHubScreen extends StatefulWidget {
  const StudioHubScreen({
    super.key,
    this.onOpenClips,
  });

  final VoidCallback? onOpenClips;

  @override
  State<StudioHubScreen> createState() => StudioHubScreenState();
}

class StudioHubScreenState extends State<StudioHubScreen> {
  final _library = VideoLibraryService();
  List<AssetEntity> _videos = const [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    // Do not probe Photos here — MainShell IndexedStack builds this tab
    // eagerly, and a library fetch can present the iOS limited-library
    // sheet over Record. MainShell calls reload() when Studio is selected.
  }

  Future<void> reload() async {
    setState(() => _loading = true);
    try {
      final granted = await PhotosPermissionService.isAccessGranted();
      if (!granted) {
        if (!mounted) return;
        setState(() {
          _videos = const [];
          _loading = false;
        });
        return;
      }
      final list = await _library.loadVideos(size: 40);
      if (!mounted) return;
      setState(() {
        _videos = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<AssetEntity?> _pickClip({required String purpose}) async {
    final granted = await PhotosPermissionService.requestAccess();
    if (!granted) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photos access is required.')),
      );
      return null;
    }
    await reload();
    if (!mounted) return null;
    if (_videos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No clips yet. Record one first, then $purpose.'),
        ),
      );
      widget.onOpenClips?.call();
      return null;
    }

    return showModalBottomSheet<AssetEntity>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        final palette = context.palette;
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.55,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Choose a clip',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _videos.length,
                    itemBuilder: (context, index) {
                      final v = _videos[index];
                      return ListTile(
                        title: Text(v.title ?? 'Recording'),
                        subtitle: Text(_fmtDuration(v.duration)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(context, v),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _fmtDuration(int seconds) {
    final d = Duration(seconds: seconds < 0 ? 0 : seconds);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.inMinutes}:${two(d.inSeconds.remainder(60))}';
  }

  Future<void> _openTrim() async {
    await AdService.instance.rewarded('hub_trim_aspect');
    if (!mounted) return;
    final clip = await _pickClip(purpose: 'trim');
    if (clip == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => VideoStudioScreen(video: clip)),
    );
    await reload();
  }

  Future<void> _openAnnotate() async {
    await AdService.instance.rewarded('hub_text_annotations');
    if (!mounted) return;
    final clip = await _pickClip(purpose: 'annotate');
    if (clip == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoAnnotateStudioScreen(video: clip),
      ),
    );
    await reload();
  }

  Future<void> _openZoom() async {
    await AdService.instance.rewarded('hub_guided_zoom');
    if (!mounted) return;
    final clip = await _pickClip(purpose: 'zoom');
    if (clip == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoZoomStudioScreen(video: clip),
      ),
    );
    await reload();
  }

  Future<void> _openMerge() async {
    await AdService.instance.rewarded('hub_merge_clips');
    if (!mounted) return;
    final granted = await PhotosPermissionService.requestAccess();
    if (!granted || !mounted) return;
    await reload();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoMergeStudioScreen(libraryVideos: _videos),
      ),
    );
    await reload();
  }

  Future<void> _openPrivacy() async {
    await AdService.instance.rewarded('hub_privacy_shield');
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()),
    );
  }

  Future<void> _openPrivacyPicker() async {
    await AdService.instance.rewarded('hub_cover_a_clip');
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ProtectClipPickerScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final topInset = MediaQuery.paddingOf(context).top;
    final clipLabel = _loading
        ? 'Loading library…'
        : _videos.isEmpty
            ? 'No clips yet — capture one first'
            : '${_videos.length} clip${_videos.length == 1 ? '' : 's'} in Photos';

    return ColoredBox(
      color: palette.background,
      child: Column(
        children: [
          _StudioTopBar(
            topInset: topInset,
            onLibrary: widget.onOpenClips,
          ),
          Expanded(
            child: RefreshIndicator(
              color: palette.accent,
              onRefresh: reload,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 48),
                children: [
                  _BenchStage(
                    clipLabel: clipLabel,
                    hasClips: _videos.isNotEmpty,
                    onPrimary: _openTrim,
                    onBrowse: widget.onOpenClips,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'WORKBENCH',
                    style: AppDesign.sectionLabel(palette.textMuted),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _ToolTile(
                          icon: Icons.content_cut_rounded,
                          title: 'Trim',
                          subtitle: 'Length · aspect',
                          onTap: _openTrim,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ToolTile(
                          icon: Icons.merge_type_rounded,
                          title: 'Merge',
                          subtitle: 'Combine clips',
                          onTap: _openMerge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _ToolTile(
                          icon: Icons.text_fields_rounded,
                          title: 'Annotate',
                          subtitle: 'Text · shapes',
                          onTap: _openAnnotate,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ToolTile(
                          icon: Icons.zoom_in_map_rounded,
                          title: 'Zoom',
                          subtitle: 'Guided focus',
                          onTap: _openZoom,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'BEFORE YOU SHARE',
                    style: AppDesign.sectionLabel(palette.textMuted),
                  ),
                  const SizedBox(height: 10),
                  _ReviewStrip(
                    onReview: _openPrivacy,
                    onCover: _openPrivacyPicker,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Exports always save a new video to Photos. Originals stay untouched.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StudioTopBar extends StatelessWidget {
  const _StudioTopBar({
    required this.topInset,
    this.onLibrary,
  });

  final double topInset;
  final VoidCallback? onLibrary;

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
                Text('BENCH', style: AppDesign.sectionLabel(palette.accent)),
                const SizedBox(height: 2),
                Text(
                  'Studio',
                  style: AppDesign.displayTitle(palette.textPrimary)
                      .copyWith(fontSize: 28),
                ),
              ],
            ),
          ),
          if (onLibrary != null)
            StudioIconButton(
              icon: Icons.grid_view_rounded,
              tooltip: 'Library',
              onPressed: onLibrary!,
            ),
        ],
      ),
    );
  }
}

class _BenchStage extends StatelessWidget {
  const _BenchStage({
    required this.clipLabel,
    required this.hasClips,
    required this.onPrimary,
    this.onBrowse,
  });

  final String clipLabel;
  final bool hasClips;
  final VoidCallback onPrimary;
  final VoidCallback? onBrowse;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: palette.divider),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.card,
            palette.elevated,
            palette.background,
          ],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -28,
            bottom: -36,
            child: IgnorePointer(
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.accent.withValues(alpha: 0.10),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: palette.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: palette.accent.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    'EXPORT TO PHOTOS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      color: palette.accent,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  hasClips
                      ? 'Pick a tool and finish the clip'
                      : 'Capture a session, then finish it here',
                  style: TextStyle(
                    fontSize: 20,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  clipLabel,
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: onPrimary,
                      icon: const Icon(Icons.content_cut_rounded, size: 18),
                      label: Text(hasClips ? 'Start with Trim' : 'Open Trim'),
                    ),
                    if (onBrowse != null)
                      TextButton(
                        onPressed: onBrowse,
                        child: const Text('Browse library'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.card,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: palette.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: palette.accentSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: palette.accent, size: 20),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.3,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewStrip extends StatelessWidget {
  const _ReviewStrip({
    required this.onReview,
    required this.onCover,
  });

  final VoidCallback onReview;
  final VoidCallback onCover;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: palette.elevated.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.divider),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ReviewAction(
              icon: Icons.visibility_off_outlined,
              label: 'Review',
              detail: 'Scan · score',
              onTap: onReview,
            ),
          ),
          Container(
            width: 1,
            height: 42,
            color: palette.divider,
          ),
          Expanded(
            child: _ReviewAction(
              icon: Icons.blur_on_rounded,
              label: 'Cover',
              detail: 'Hide info',
              onTap: onCover,
              accent: AppColors.linkBlue,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewAction extends StatelessWidget {
  const _ReviewAction({
    required this.icon,
    required this.label,
    required this.detail,
    required this.onTap,
    this.accent,
  });

  final IconData icon;
  final String label;
  final String detail;
  final VoidCallback onTap;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = accent ?? palette.accent;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  Text(
                    detail,
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: palette.textMuted),
          ],
        ),
      ),
    );
  }
}
