import 'package:photo_manager/photo_manager.dart';

/// Outcome of a Photos access check or request.
enum PhotosAccess {
  granted,
  limited,
  denied,
  unavailable,
}

extension PhotosAccessX on PhotosAccess {
  bool get hasAccess =>
      this == PhotosAccess.granted || this == PhotosAccess.limited;
}

/// Photos library access without prompting until explicitly requested.
abstract final class PhotosPermissionService {
  static const _requestOption = PermissionRequestOption(
    iosAccessLevel: IosAccessLevel.readWrite,
  );

  /// Set after Photos access is granted (Home, Clips, or recording).
  static bool libraryBrowseUnlocked = false;

  static bool get canBrowseLibrary => libraryBrowseUnlocked;

  /// Call when the user opens Home (recent clips), Clips, or begins recording.
  static void unlockLibraryBrowse() {
    libraryBrowseUnlocked = true;
  }

  static PhotosAccess _map(PermissionState state) {
    if (state == PermissionState.authorized) return PhotosAccess.granted;
    if (state == PermissionState.limited) return PhotosAccess.limited;
    return PhotosAccess.denied;
  }

  /// Current Photos access without showing a prompt.
  static Future<PhotosAccess> currentAccess() async {
    try {
      final state = await PhotoManager.getPermissionState(
        requestOption: _requestOption,
      );
      final access = _map(state);
      if (access.hasAccess) unlockLibraryBrowse();
      return access;
    } catch (_) {
      return PhotosAccess.unavailable;
    }
  }

  /// Returns whether Photos access is already granted (no system prompt).
  static Future<bool> isAccessGranted() async {
    final access = await currentAccess();
    return access.hasAccess;
  }

  /// Shows the system Photos permission prompt when needed.
  static Future<bool> requestAccess() async {
    unlockLibraryBrowse();
    try {
      final state = await PhotoManager.requestPermissionExtend(
        requestOption: _requestOption,
      );
      final access = _map(state);
      if (!access.hasAccess) return false;
      unlockLibraryBrowse();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Requests access if needed; returns the resulting access level.
  static Future<PhotosAccess> ensureAccess() async {
    final current = await currentAccess();
    if (current.hasAccess) {
      unlockLibraryBrowse();
      return current;
    }
    final granted = await requestAccess();
    if (!granted) return PhotosAccess.denied;
    return currentAccess();
  }

  /// Lets the user expand a limited Photos selection (iOS).
  static Future<void> presentLimitedLibraryPicker() async {
    try {
      await PhotoManager.presentLimited();
    } catch (_) {
      // Older platforms / denied states have nothing to present.
    }
  }

  static Future<void> openSystemSettings() => PhotoManager.openSetting();
}
