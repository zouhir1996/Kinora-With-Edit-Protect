import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../services/photos_permission_service.dart';
import '../../models/privacy_video_state.dart';
import '../../services/privacy_storage_service.dart';
import '../../services/video_library_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_design.dart';
import '../../theme/context_extensions.dart';
import '../../widgets/privacy_status_badge.dart';
import '../../widgets/vault_screen_header.dart';
import '../tools/video_info_picker_screen.dart';
import 'privacy_studio_screen.dart';
import 'protect_clip_picker_screen.dart';

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => PrivacyScreenState();
}

class PrivacyScreenState extends State<PrivacyScreen> {
  final _storage = PrivacyStorageService.instance;
  final _library = VideoLibraryService();
  int _needsReview = 0;
  int _protected = 0;
  List<AssetEntity> _recentClips = const [];
  Map<String, PrivacyVideoState> _states = {};
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() => _loadDashboard();

  Future<void> _loadDashboard() async {
    setState(() => _loading = true);
    try {
      final access = await PhotosPermissionService.ensureAccess();
      if (!access.hasAccess) {
        if (mounted) {
          setState(() {
            _needsReview = 0;
            _protected = 0;
            _recentClips = const [];
            _states = {};
            _loading = false;
          });
        }
        return;
      }

      final assets = await _library.loadVideos(size: 40);
      final states = await _storage.loadMany(assets.map((a) => a.id));

      var needsReview = 0;
      var protected = 0;
      for (final state in states.values) {
        if (state.needsReview) needsReview++;
        if (state.status == PrivacyClipStatus.protected ||
            state.status == PrivacyClipStatus.safeToShare) {
          protected++;
        }
      }

      if (!mounted) return;
      setState(() {
        _recentClips = assets.take(8).toList();
        _states = states;
        _needsReview = needsReview;
        _protected = protected;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openStudio(AssetEntity video) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => PrivacyStudioScreen(video: video),
          ),
        )
        .then((_) => _loadDashboard());
  }

  void _openVideoInfo() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const VideoInfoPickerScreen()),
    );
  }

  void _openProtectPicker() {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => const ProtectClipPickerScreen(),
          ),
        )
        .then((_) => _loadDashboard());
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: palette.background,
      body: RefreshIndicator(
      onRefresh: _loadDashboard,
      color: AppColors.primaryOrange,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: VaultScreenHeader(
              title: 'Review',
              subtitle: 'On-device scan, covers, and a safer export',
              trailing: [
                if (canPop)
                  VaultIconAction(
                    icon: Icons.close_rounded,
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: AppDesign.accentBarCard(
                  background: palette.card,
                  accent: palette.accent,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: palette.accentSoft,
                            borderRadius:
                                BorderRadius.circular(AppDesign.radiusSm),
                          ),
                          child: Icon(
                            Icons.security_rounded,
                            color: palette.accent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'On-device redaction',
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Scan for sensitive text, cover what matters, and export a safer copy — all on your iPhone. Creating a new clip is optional.',
                      style: TextStyle(
                        color: palette.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _MetricBox(
                            value: '$_needsReview',
                            label: 'Need review',
                            accent: true,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _MetricBox(
                            value: '$_protected',
                            label: 'Protected',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _openProtectPicker,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Choose a clip from Photos'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_recentClips.isEmpty)
            const _EmptyState()
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
                child: Row(
                  children: [
                    Container(
                      width: 4,
                      height: 16,
                      decoration: BoxDecoration(
                        color: palette.accent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Recent clips',
                      style: AppDesign.sectionLabel(palette.textPrimary),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final clip = _recentClips[index];
                    final state = _states[clip.id] ??
                        PrivacyVideoState.unreviewed(clip.id);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _RecentClipCard(
                        title: clip.title ?? 'Clip',
                        state: state,
                        onProtect: () => _openStudio(clip),
                      ),
                    );
                  },
                  childCount: _recentClips.length,
                ),
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: Material(
                color: palette.elevated,
                borderRadius: BorderRadius.circular(AppDesign.radiusMd),
                child: ListTile(
                  onTap: _openVideoInfo,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppDesign.radiusMd),
                  ),
                  leading: Icon(Icons.info_outline_rounded, color: palette.accent),
                  title: Text(
                    'Clip details',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Inspect resolution, duration, and format',
                    style: TextStyle(color: palette.textSecondary),
                  ),
                  trailing: Icon(Icons.chevron_right, color: palette.textSecondary),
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

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'Choose a video from Photos to cover sensitive info, or create a new clip when you need one.',
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.textSecondary),
        ),
      ),
    );
  }
}

class _MetricBox extends StatelessWidget {
  const _MetricBox({
    required this.value,
    required this.label,
    this.accent = false,
  });

  final String value;
  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent ? palette.accent : palette.elevated,
        borderRadius: BorderRadius.circular(AppDesign.radiusSm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              color: accent ? Colors.white : palette.textPrimary,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: accent
                  ? Colors.white.withValues(alpha: 0.9)
                  : palette.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentClipCard extends StatelessWidget {
  const _RecentClipCard({
    required this.title,
    required this.state,
    required this.onProtect,
  });

  final String title;
  final PrivacyVideoState state;
  final VoidCallback onProtect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.card,
      borderRadius: BorderRadius.circular(AppDesign.radiusMd),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onProtect,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: palette.divider),
            borderRadius: BorderRadius.circular(AppDesign.radiusMd),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: palette.accentSoft,
                  borderRadius: BorderRadius.circular(AppDesign.radiusSm),
                ),
                child: Icon(Icons.blur_on, color: palette.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    PrivacyStatusBadge(state: state),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: palette.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
