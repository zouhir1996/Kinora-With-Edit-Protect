import 'package:flutter/material.dart';

import '../../core/identity/product_identity.dart';
import '../../theme/app_design.dart';
import '../../theme/context_extensions.dart';

/// Editorial page masthead for Kinora screens.
class StudioMasthead extends StatelessWidget {
  const StudioMasthead({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing = const [],
    this.eyebrow = ProductIdentity.shortName,
  });

  final String title;
  final String? subtitle;
  final List<Widget> trailing;
  final String eyebrow;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final topInset = MediaQuery.paddingOf(context).top;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.headerGradientStart, palette.headerGradientEnd],
        ),
        border: Border(bottom: BorderSide(color: palette.divider)),
      ),
      padding: EdgeInsets.fromLTRB(20, topInset + 12, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow.toUpperCase(),
            style: AppDesign.sectionLabel(palette.accent),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesign.displayTitle(palette.textPrimary)
                          .copyWith(fontSize: 30),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        subtitle!,
                        style: AppDesign.subtitle(palette.textSecondary),
                      ),
                    ],
                  ],
                ),
              ),
              ...trailing,
            ],
          ),
        ],
      ),
    );
  }
}

class StudioIconButton extends StatelessWidget {
  const StudioIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: palette.elevated,
        foregroundColor: palette.textPrimary,
        shape: const StadiumBorder(),
      ),
      icon: Icon(icon, size: 20),
    );
  }
}

