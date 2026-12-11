import 'package:flutter/services.dart';

import 'platform_ids.dart';

/// Typed access to native Kinora channels.
abstract final class NativeChannels {
  static const MethodChannel replayKit =
      MethodChannel(PlatformIds.replayKitChannel);
  static const MethodChannel photos = MethodChannel(PlatformIds.photosChannel);
}
