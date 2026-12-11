import AVFoundation
import Foundation
import VideoToolbox

/// App Group keys for encode quality (written by Runner, read by Broadcast Extension).
enum BroadcastQualityKeys {
  static let appGroupId = "group.com.kinora.screenrecorder.redact.capture"
  static let preset = "replaykit_quality_preset"
  static let preferHevc = "replaykit_prefer_hevc"

  static let reportWidth = "replaykit_report_width"
  static let reportHeight = "replaykit_report_height"
  static let reportBitrate = "replaykit_report_bitrate"
  static let reportCodec = "replaykit_report_codec"
  static let reportFps = "replaykit_report_fps"
  static let reportFileSize = "replaykit_report_file_size"
  static let reportDuration = "replaykit_report_duration"
  static let reportPreset = "replaykit_report_preset"
  static let reportMaxLongEdge = "replaykit_report_max_long_edge"
  static let reportRequestedBitrate = "replaykit_report_requested_bitrate"
}

enum BroadcastQualityPreset: String {
  case high
  case standard
  case efficient

  static func load(from defaults: UserDefaults?) -> BroadcastQualityPreset {
    guard let raw = defaults?.string(forKey: BroadcastQualityKeys.preset),
          let preset = BroadcastQualityPreset(rawValue: raw) else {
      return .standard
    }
    return preset
  }

  /// Practical encode profile. Resolution never exceeds the screen sample size.
  var targetBitrate: Int {
    switch self {
    case .high: return 10_000_000
    case .standard: return 6_000_000
    case .efficient: return 3_500_000
    }
  }

  /// Caps the long edge for Efficient; nil keeps native screen size.
  var maxLongEdge: Int? {
    switch self {
    case .high, .standard: return nil
    case .efficient: return 1280
    }
  }

  var maxKeyFrameInterval: Int {
    switch self {
    case .high: return 30
    case .standard: return 30
    case .efficient: return 45
    }
  }

  /// Soft FPS ceiling via frame drop (cannot force higher than ReplayKit delivers).
  var targetFps: Double? {
    switch self {
    case .high, .standard: return nil
    case .efficient: return 30
    }
  }

  var preferHEVC: Bool {
    switch self {
    case .high: return true
    case .standard, .efficient: return false
    }
  }
}

enum BroadcastQualitySettings {
  static func sharedDefaults() -> UserDefaults? {
    UserDefaults(suiteName: BroadcastQualityKeys.appGroupId)
  }

  static func currentPreset() -> BroadcastQualityPreset {
    BroadcastQualityPreset.load(from: sharedDefaults())
  }

  static func preferHEVCOverride() -> Bool? {
    guard let defaults = sharedDefaults(),
          defaults.object(forKey: BroadcastQualityKeys.preferHevc) != nil else {
      return nil
    }
    return defaults.bool(forKey: BroadcastQualityKeys.preferHevc)
  }

  static func setPreset(_ preset: BroadcastQualityPreset, preferHEVC: Bool?) {
    guard let defaults = sharedDefaults() else { return }
    defaults.set(preset.rawValue, forKey: BroadcastQualityKeys.preset)
    if let preferHEVC {
      defaults.set(preferHEVC, forKey: BroadcastQualityKeys.preferHevc)
    } else {
      defaults.removeObject(forKey: BroadcastQualityKeys.preferHevc)
    }
    defaults.synchronize()
  }

  static func scaledSize(sourceWidth: Int, sourceHeight: Int, maxLongEdge: Int?) -> (Int, Int) {
    var width = max(sourceWidth, 2)
    var height = max(sourceHeight, 2)
    if let maxLongEdge {
      let longEdge = max(width, height)
      if longEdge > maxLongEdge {
        let scale = Double(maxLongEdge) / Double(longEdge)
        width = max(Int((Double(width) * scale).rounded()), 2)
        height = max(Int((Double(height) * scale).rounded()), 2)
      }
    }
    if width % 2 != 0 { width -= 1 }
    if height % 2 != 0 { height -= 1 }
    return (max(width, 2), max(height, 2))
  }

  static func isHEVCEncodeAvailable() -> Bool {
    VTIsHardwareDecodeSupported(kCMVideoCodecType_HEVC)
  }

  static func clearReport() {
    guard let defaults = sharedDefaults() else { return }
    [
      BroadcastQualityKeys.reportWidth,
      BroadcastQualityKeys.reportHeight,
      BroadcastQualityKeys.reportBitrate,
      BroadcastQualityKeys.reportCodec,
      BroadcastQualityKeys.reportFps,
      BroadcastQualityKeys.reportFileSize,
      BroadcastQualityKeys.reportDuration,
      BroadcastQualityKeys.reportPreset,
      BroadcastQualityKeys.reportMaxLongEdge,
      BroadcastQualityKeys.reportRequestedBitrate,
    ].forEach { defaults.removeObject(forKey: $0) }
    defaults.synchronize()
  }

  static func writeReport(
    width: Int,
    height: Int,
    bitrate: Int,
    codec: String,
    fps: Double,
    fileSize: Int64,
    duration: Double,
    preset: String,
    maxLongEdge: Int,
    requestedBitrate: Int
  ) {
    guard let defaults = sharedDefaults() else { return }
    defaults.set(width, forKey: BroadcastQualityKeys.reportWidth)
    defaults.set(height, forKey: BroadcastQualityKeys.reportHeight)
    defaults.set(bitrate, forKey: BroadcastQualityKeys.reportBitrate)
    defaults.set(codec, forKey: BroadcastQualityKeys.reportCodec)
    defaults.set(fps, forKey: BroadcastQualityKeys.reportFps)
    defaults.set(fileSize, forKey: BroadcastQualityKeys.reportFileSize)
    defaults.set(duration, forKey: BroadcastQualityKeys.reportDuration)
    defaults.set(preset, forKey: BroadcastQualityKeys.reportPreset)
    defaults.set(maxLongEdge, forKey: BroadcastQualityKeys.reportMaxLongEdge)
    defaults.set(requestedBitrate, forKey: BroadcastQualityKeys.reportRequestedBitrate)
    defaults.synchronize()
  }

  static func readReport() -> [String: Any] {
    guard let defaults = sharedDefaults() else { return [:] }
    var map: [String: Any] = [:]
    let width = defaults.integer(forKey: BroadcastQualityKeys.reportWidth)
    let height = defaults.integer(forKey: BroadcastQualityKeys.reportHeight)
    if width > 0 { map["width"] = width }
    if height > 0 { map["height"] = height }
    let bitrate = defaults.integer(forKey: BroadcastQualityKeys.reportBitrate)
    if bitrate > 0 { map["bitrate"] = bitrate }
    if let codec = defaults.string(forKey: BroadcastQualityKeys.reportCodec), !codec.isEmpty {
      map["codec"] = codec
    }
    let fps = defaults.double(forKey: BroadcastQualityKeys.reportFps)
    if fps > 0 { map["fps"] = fps }
    let fileSize = defaults.object(forKey: BroadcastQualityKeys.reportFileSize) as? NSNumber
    if let fileSize { map["fileSize"] = fileSize.int64Value }
    let duration = defaults.double(forKey: BroadcastQualityKeys.reportDuration)
    if duration > 0 { map["duration"] = duration }
    if let preset = defaults.string(forKey: BroadcastQualityKeys.reportPreset) {
      map["preset"] = preset
    }
    let maxLong = defaults.integer(forKey: BroadcastQualityKeys.reportMaxLongEdge)
    if maxLong > 0 { map["maxLongEdge"] = maxLong }
    let requested = defaults.integer(forKey: BroadcastQualityKeys.reportRequestedBitrate)
    if requested > 0 { map["requestedBitrate"] = requested }
    return map
  }
}
