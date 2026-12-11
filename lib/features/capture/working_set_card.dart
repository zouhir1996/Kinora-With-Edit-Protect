import 'package:flutter/material.dart';

import '../../theme/app_design.dart';
import '../../theme/context_extensions.dart';

/// Capture-home entry to the local pin shelf. Does not touch recording.
class WorkingSetCard extends StatelessWidget {
  const WorkingSetCard({
    super.key,
    required this.count,
    this.onOpen,
  });

  final int count;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final hasPins = count > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(AppDesign.radiusMd),
          child: Ink(
            decoration: AppDesign.premiumCard(
              background: palette.card,
              border: palette.divider,
              shadow: palette.cardShadow,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: palette.accentSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    hasPins ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                    size: 18,
                    color: palette.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasPins ? 'Working set' : 'Start a working set',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasPins
                            ? '$count pinned in Library · notes stay on this iPhone'
                            : 'Pin recordings in Library to keep a short list handy',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onOpen != null)
                  Icon(Icons.chevron_right, color: palette.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
