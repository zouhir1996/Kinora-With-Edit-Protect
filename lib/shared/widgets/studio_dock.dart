import 'package:flutter/material.dart';

import '../../theme/app_design.dart';
import '../../theme/context_extensions.dart';

enum AppTab { record, studio, clips, settings }

/// Floating studio dock. Tab values stay stable so ad placements do not change.
class StudioDock extends StatelessWidget {
  const StudioDock({
    super.key,
    required this.currentTab,
    required this.onTabSelected,
  });

  final AppTab currentTab;
  final ValueChanged<AppTab> onTabSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset > 0 ? bottomInset : 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.bottomNavBackground,
          borderRadius: BorderRadius.circular(AppDesign.radiusXl),
          border: Border.all(color: palette.divider),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: [
              _Slot(
                icon: Icons.radio_button_checked,
                label: 'Capture',
                active: currentTab == AppTab.record,
                onTap: () => onTabSelected(AppTab.record),
              ),
              _Slot(
                icon: Icons.movie_filter_outlined,
                label: 'Studio',
                active: currentTab == AppTab.studio,
                onTap: () => onTabSelected(AppTab.studio),
              ),
              _Slot(
                icon: Icons.grid_view_rounded,
                label: 'Library',
                active: currentTab == AppTab.clips,
                onTap: () => onTabSelected(AppTab.clips),
              ),
              _Slot(
                icon: Icons.tune_rounded,
                label: 'More',
                active: currentTab == AppTab.settings,
                onTap: () => onTabSelected(AppTab.settings),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Expanded(
      child: AnimatedContainer(
        duration: AppDesign.motionFast,
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: active ? palette.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(AppDesign.radiusLg),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppDesign.radiusLg),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: active ? palette.onAccent : palette.textSecondary,
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? palette.onAccent : palette.textSecondary,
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

