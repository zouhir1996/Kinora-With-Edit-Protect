import 'package:flutter/material.dart';

import '../core/identity/product_identity.dart';
import '../services/photos_permission_service.dart';
import '../theme/app_colors.dart';
import '../theme/context_extensions.dart';

class PhotosPermissionView extends StatelessWidget {
  const PhotosPermissionView({
    super.key,
    this.title = 'Photos access required',
    this.message = _defaultMessage,
    this.onAccessChanged,
  });

  static const String _defaultMessage =
      'Allow Photos access so ${ProductIdentity.displayName} can save '
      'recordings and open clips you choose to edit or share.';

  final String title;
  final String message;
  final VoidCallback? onAccessChanged;

  Future<void> _request(BuildContext context) async {
    final access = await PhotosPermissionService.ensureAccess();
    if (!context.mounted) return;
    if (access.hasAccess) {
      onAccessChanged?.call();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Photos access is still off. You can enable it in Settings.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.photo_library_outlined,
              size: 64,
              color: palette.textSecondary,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => _request(context),
              child: const Text('Allow Photos access'),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: PhotosPermissionService.openSystemSettings,
              style: TextButton.styleFrom(foregroundColor: AppColors.gold),
              child: const Text('Open Settings'),
            ),
          ],
        ),
      ),
    );
  }
}
