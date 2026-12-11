import Foundation
import VideoToolbox

/// Writes quality presets and reads encode reports from the App Group (Runner side).
enum BroadcastQualityReader {
  private static let appGroupId = "group.com.kinora.screenrecorder.redact.capture"

  private enum Key {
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

  static func setQualityPreset(_ preset: String, preferHEVC: Bool?) {
    guard let defaults = UserDefaults(suiteName: appGroupId) else { return }
    defaults.set(preset, forKey: Key.preset)
    if let preferHEVC {
      defaults.set(preferHEVC, forKey: Key.preferHevc)
    } else {
      defaults.removeObject(forKey: Key.preferHevc)
    }
    defaults.synchronize()
  }

  static func isHEVCEncodeLikelyAvailable() -> Bool {
    VTIsHardwareDecodeSupported(kCMVideoCodecType_HEVC)
  }

  static func qualityReportDictionary() -> [String: Any] {
    guard let defaults = UserDefaults(suiteName: appGroupId) else { return [:] }
    var map: [String: Any] = [:]
    let width = defaults.integer(forKey: Key.reportWidth)
    let height = defaults.integer(forKey: Key.reportHeight)
    if width > 0 { map["width"] = width }
    if height > 0 { map["height"] = height }
    let bitrate = defaults.integer(forKey: Key.reportBitrate)
    if bitrate > 0 { map["bitrate"] = bitrate }
    if let codec = defaults.string(forKey: Key.reportCodec), !codec.isEmpty {
      map["codec"] = codec
    }
    let fps = defaults.double(forKey: Key.reportFps)
    if fps > 0 { map["fps"] = fps }
    if let fileSize = defaults.object(forKey: Key.reportFileSize) as? NSNumber {
      map["fileSize"] = fileSize.int64Value
    }
    let duration = defaults.double(forKey: Key.reportDuration)
    if duration > 0 { map["duration"] = duration }
    if let preset = defaults.string(forKey: Key.reportPreset) {
      map["preset"] = preset
    }
    let maxLong = defaults.integer(forKey: Key.reportMaxLongEdge)
    if maxLong > 0 { map["maxLongEdge"] = maxLong }
    let requested = defaults.integer(forKey: Key.reportRequestedBitrate)
    if requested > 0 { map["requestedBitrate"] = requested }
    map["hevcAvailable"] = isHEVCEncodeLikelyAvailable()
    map["selectedPreset"] = defaults.string(forKey: Key.preset) ?? "standard"
    return map
  }
}
