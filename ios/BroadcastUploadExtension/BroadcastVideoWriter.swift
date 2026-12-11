import AVFoundation
import CoreImage
import CoreMedia
import Darwin
import ReplayKit
import VideoToolbox

/// Encodes ReplayKit broadcast sample buffers to MP4 using App Group quality presets.
///
/// All AVAssetWriter access is serialized on `writerQueue`. ReplayKit may deliver
/// video/audio on different threads; the writer is not thread-safe.
final class BroadcastVideoWriter {
  private let debug = BroadcastAudioDebugReporter.shared
  private let ciContext = CIContext(options: [.useSoftwareRenderer: false])
  private let writerQueue = DispatchQueue(label: "com.kinora.screenrecorder.redact.broadcast.writer")

  private var assetWriter: AVAssetWriter?
  private var videoInput: AVAssetWriterInput?
  private var pixelBufferAdaptor: AVAssetWriterInputPixelBufferAdaptor?
  private var audioInput: AVAssetWriterInput?

  private var isWriting = false
  private var isFinishing = false
  private var videoConfigured = false
  private var audioConfigured = false
  private var sessionStartTime: CMTime?
  private var lastVideoTime: CMTime = .invalid
  private var lastWrittenPts: CMTime = .invalid
  private(set) var outputURL: URL?
  private var writtenFrameCount = 0

  /// Safe to call from any thread after `finish` completes.
  var finalizedFrameCount: Int {
    writerQueue.sync { writtenFrameCount }
  }

  private var preset: BroadcastQualityPreset = .standard
  private var outputWidth = 0
  private var outputHeight = 0
  private var configuredBitrate = 6_000_000
  private var configuredCodec = "H.264"
  private var needsScaling = false
  private var minFrameInterval: CMTime = .invalid
  /// Soft deadline to start without audio (mic-off / delayed mic sheet).
  private var videoOnlyStartDeadline: Date?
  private var cachedAudioMode: BroadcastAudioMode = .micOnly

  private var pendingVideoBuffers: [CMSampleBuffer] = []
  private let maxPendingVideoBuffers = 45
  /// Short live backlog when the encoder briefly is not ready (avoids 1s stubs).
  private var liveVideoBacklog: [CMSampleBuffer] = []
  private let maxLiveVideoBacklog = 12

  private var audioMode: BroadcastAudioMode { cachedAudioMode }

  func prepareOutputFile(in containerURL: URL) throws -> URL {
    try writerQueue.sync {
      let recordingsDir = containerURL.appendingPathComponent("Recordings", isDirectory: true)
      try FileManager.default.createDirectory(at: recordingsDir, withIntermediateDirectories: true)
      Self.cleanupOldRecordings(in: recordingsDir, keepingNewest: 8)

      let fileURL = recordingsDir.appendingPathComponent(
        "broadcast_\(Int(Date().timeIntervalSince1970)).mp4"
      )
      if FileManager.default.fileExists(atPath: fileURL.path) {
        try? FileManager.default.removeItem(at: fileURL)
      }

      resetSessionState()
      outputURL = fileURL
      preset = BroadcastQualitySettings.currentPreset()
      cachedAudioMode = debug.readModeFromAppGroup()
      BroadcastQualitySettings.clearReport()
      if let fps = preset.targetFps {
        minFrameInterval = CMTime(value: 1, timescale: CMTimeScale(max(fps.rounded(), 1)))
      } else {
        minFrameInterval = .invalid
      }
      return fileURL
    }
  }

  func append(_ sampleBuffer: CMSampleBuffer, type: RPSampleBufferType) {
    guard CMSampleBufferDataIsReady(sampleBuffer) else { return }

    // ReplayKit reclaims buffers after processSampleBuffer returns. Copy before
    // hopping to the writer queue when we cannot process synchronously fast enough.
    // Using sync keeps the original buffer valid for the duration of handling.
    writerQueue.sync {
      guard !isFinishing else { return }
      switch type {
      case .video:
        handleVideo(sampleBuffer)
      case .audioApp:
        handleAppAudio(sampleBuffer)
      case .audioMic:
        handleMicAudio(sampleBuffer)
      @unknown default:
        break
      }
    }
  }

  func finish(completion: @escaping (Result<URL, Error>) -> Void) {
    writerQueue.async {
      self.isFinishing = true

      guard let writer = self.assetWriter, let url = self.outputURL else {
        self.debug.finalizeReport(writer: nil, outputURL: nil)
        completion(
          .failure(
            NSError(
              domain: "Kinora",
              code: 4,
              userInfo: [NSLocalizedDescriptionKey: "No video was written (writer not configured)."]
            )
          )
        )
        return
      }

      if writer.status == .failed {
        self.debug.finalizeReport(writer: writer, outputURL: url)
        completion(
          .failure(
            writer.error ?? NSError(
              domain: "Kinora",
              code: 8,
              userInfo: [NSLocalizedDescriptionKey: "Recorder failed during capture."]
            )
          )
        )
        return
      }

      // Mic-off (and very short) sessions may still be waiting for audio when
      // the user stops. Start a video-only session from deep-copied pending frames.
      if !self.isWriting {
        if self.videoConfigured,
           self.writtenFrameCount > 0 || !self.pendingVideoBuffers.isEmpty {
          if let first = self.pendingVideoBuffers.first {
            self.sessionStartTime = CMSampleBufferGetPresentationTimeStamp(first)
          }
          self.startWritingSession()
        }
      }

      if self.isWriting {
        self.flushLiveVideoBacklog()
      }

      guard self.isWriting, writer.status == .writing else {
        writer.cancelWriting()
        self.debug.finalizeReport(writer: writer, outputURL: url)
        completion(
          .failure(
            NSError(
              domain: "Kinora",
              code: 5,
              userInfo: [NSLocalizedDescriptionKey: "No video frames were captured."]
            )
          )
        )
        return
      }

      self.pendingVideoBuffers.removeAll(keepingCapacity: false)
      self.liveVideoBacklog.removeAll(keepingCapacity: false)

      // Do not call endSession(atSourceTime:) — with ReplayKit PTS it can truncate
      // the movie to the first fragment. markAsFinished + finishWriting is enough.
      // Video-only (mic off) has no audio input — only mark audio when configured.
      self.videoInput?.markAsFinished()
      if self.audioConfigured {
        self.audioInput?.markAsFinished()
      }

      writer.finishWriting { [weak self] in
        guard let self else {
          completion(.failure(NSError(domain: "Kinora", code: 7, userInfo: nil)))
          return
        }
        self.debug.finalizeReport(writer: writer, outputURL: url)
        if writer.status == .completed {
          self.publishQualityReport(for: url)
          completion(.success(url))
        } else {
          completion(
            .failure(
              writer.error ?? NSError(
                domain: "Kinora",
                code: 6,
                userInfo: [NSLocalizedDescriptionKey: "Failed to finalize MP4 file."]
              )
            )
          )
        }
      }
    }
  }

  // MARK: - Video

  private func resetSessionState() {
    assetWriter = nil
    videoInput = nil
    pixelBufferAdaptor = nil
    audioInput = nil
    isWriting = false
    isFinishing = false
    videoConfigured = false
    audioConfigured = false
    sessionStartTime = nil
    lastVideoTime = .invalid
    lastWrittenPts = .invalid
    writtenFrameCount = 0
    needsScaling = false
    videoOnlyStartDeadline = nil
    pendingVideoBuffers.removeAll(keepingCapacity: false)
    liveVideoBacklog.removeAll(keepingCapacity: false)
  }

  private func handleVideo(_ sampleBuffer: CMSampleBuffer) {
    do {
      if !videoConfigured {
        try configureVideo(with: sampleBuffer)
      }
    } catch {
      assetWriter?.cancelWriting()
      return
    }

    guard let writer = assetWriter, writer.status != .failed, let videoInput else { return }

    let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
    if minFrameInterval.isValid, lastWrittenPts.isValid {
      let delta = CMTimeSubtract(pts, lastWrittenPts)
      if CMTimeCompare(delta, minFrameInterval) < 0 {
        return
      }
    }

    debug.recordVideoFrame()
    lastVideoTime = pts

    // Audio inputs must be added before startWriting. Wait briefly for the first
    // mic/app buffer; if none arrives (mic off), start video-only.
    //
    // Pending frames are deep-copied: ReplayKit reclaims pixel memory when
    // processSampleBuffer returns, so a shallow CMSampleBufferCreateCopy is
    // not enough — that is what previously broke mic-off saves.
    if !isWriting {
      if videoOnlyStartDeadline == nil {
        videoOnlyStartDeadline = Date().addingTimeInterval(0.15)
      }
      enqueuePendingVideo(sampleBuffer)
      let deadlineReached = videoOnlyStartDeadline.map { Date() >= $0 } ?? false
      if audioConfigured || deadlineReached || pendingVideoBuffers.count >= 8 {
        if let first = pendingVideoBuffers.first {
          sessionStartTime = CMSampleBufferGetPresentationTimeStamp(first)
        }
        startWritingSession()
      }
      return
    }

    flushLiveVideoBacklog()
    if appendVideoBuffer(sampleBuffer, to: videoInput) {
      lastWrittenPts = pts
      writtenFrameCount += 1
    } else {
      enqueueLiveVideo(sampleBuffer)
    }
  }

  private func configureVideo(with sampleBuffer: CMSampleBuffer) throws {
    guard let outputURL else {
      throw NSError(
        domain: "Kinora",
        code: 1,
        userInfo: [NSLocalizedDescriptionKey: "Output URL was not prepared."]
      )
    }
    guard let formatDescription = CMSampleBufferGetFormatDescription(sampleBuffer) else {
      throw NSError(
        domain: "Kinora",
        code: 2,
        userInfo: [NSLocalizedDescriptionKey: "Missing video format description."]
      )
    }

    let dimensions = CMVideoFormatDescriptionGetDimensions(formatDescription)
    let sourceWidth = max(Int(dimensions.width), 2)
    let sourceHeight = max(Int(dimensions.height), 2)
    let scaled = BroadcastQualitySettings.scaledSize(
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      maxLongEdge: preset.maxLongEdge
    )
    outputWidth = scaled.0
    outputHeight = scaled.1
    needsScaling = outputWidth != sourceWidth || outputHeight != sourceHeight
    configuredBitrate = preset.targetBitrate

    let preferHEVC = BroadcastQualitySettings.preferHEVCOverride() ?? preset.preferHEVC
    let writer = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)

    var codec = AVVideoCodecType.h264
    var codecLabel = "H.264"
    if preferHEVC, Self.canEncodeHEVC(width: outputWidth, height: outputHeight) {
      codec = .hevc
      codecLabel = "HEVC"
    }
    configuredCodec = codecLabel

    var compression: [String: Any] = [
      AVVideoAverageBitRateKey: configuredBitrate,
      AVVideoMaxKeyFrameIntervalKey: preset.maxKeyFrameInterval,
      AVVideoExpectedSourceFrameRateKey: 30,
    ]
    if codec == .h264 {
      compression[AVVideoProfileLevelKey] = AVVideoProfileLevelH264HighAutoLevel
    }

    let videoSettings: [String: Any] = [
      AVVideoCodecKey: codec,
      AVVideoWidthKey: outputWidth,
      AVVideoHeightKey: outputHeight,
      AVVideoCompressionPropertiesKey: compression,
    ]
    let videoIn = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    videoIn.expectsMediaDataInRealTime = true

    guard writer.canAdd(videoIn) else {
      if codec == .hevc {
        codec = .h264
        codecLabel = "H.264"
        configuredCodec = codecLabel
        compression[AVVideoProfileLevelKey] = AVVideoProfileLevelH264HighAutoLevel
        let fallbackSettings: [String: Any] = [
          AVVideoCodecKey: codec,
          AVVideoWidthKey: outputWidth,
          AVVideoHeightKey: outputHeight,
          AVVideoCompressionPropertiesKey: compression,
        ]
        let fallbackIn = AVAssetWriterInput(mediaType: .video, outputSettings: fallbackSettings)
        fallbackIn.expectsMediaDataInRealTime = true
        guard writer.canAdd(fallbackIn) else {
          throw writer.error ?? NSError(
            domain: "Kinora",
            code: 3,
            userInfo: [NSLocalizedDescriptionKey: "Cannot add video input to writer."]
          )
        }
        writer.add(fallbackIn)
        videoInput = fallbackIn
        if needsScaling {
          pixelBufferAdaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: fallbackIn,
            sourcePixelBufferAttributes: [
              kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
              kCVPixelBufferWidthKey as String: outputWidth,
              kCVPixelBufferHeightKey as String: outputHeight,
            ]
          )
        }
        assetWriter = writer
        videoConfigured = true
        sessionStartTime = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        return
      }
      throw writer.error ?? NSError(
        domain: "Kinora",
        code: 3,
        userInfo: [NSLocalizedDescriptionKey: "Cannot add video input to writer."]
      )
    }
    writer.add(videoIn)

    if needsScaling {
      pixelBufferAdaptor = AVAssetWriterInputPixelBufferAdaptor(
        assetWriterInput: videoIn,
        sourcePixelBufferAttributes: [
          kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
          kCVPixelBufferWidthKey as String: outputWidth,
          kCVPixelBufferHeightKey as String: outputHeight,
        ]
      )
    } else {
      pixelBufferAdaptor = nil
    }

    assetWriter = writer
    videoInput = videoIn
    videoConfigured = true
    sessionStartTime = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
  }

  private static func canEncodeHEVC(width: Int, height: Int) -> Bool {
    let probeURL = FileManager.default.temporaryDirectory
      .appendingPathComponent("kinora_hevc_probe_\(UUID().uuidString).mp4")
    defer { try? FileManager.default.removeItem(at: probeURL) }
    guard let writer = try? AVAssetWriter(outputURL: probeURL, fileType: .mp4) else {
      return false
    }
    let settings: [String: Any] = [
      AVVideoCodecKey: AVVideoCodecType.hevc,
      AVVideoWidthKey: max(width - (width % 2), 2),
      AVVideoHeightKey: max(height - (height % 2), 2),
    ]
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
    return writer.canAdd(input)
  }

  private static func cleanupOldRecordings(in directory: URL, keepingNewest keep: Int) {
    let fm = FileManager.default
    guard let files = try? fm.contentsOfDirectory(
      at: directory,
      includingPropertiesForKeys: [.contentModificationDateKey],
      options: [.skipsHiddenFiles]
    ) else { return }

    let mp4s = files.filter { $0.pathExtension.lowercased() == "mp4" }
    guard mp4s.count > keep else { return }

    let defaults = UserDefaults(suiteName: BroadcastQualityKeys.appGroupId)
    let pendingStatus = defaults?.string(forKey: "replaykit_broadcast_status") ?? ""
    let pendingPath = defaults?.string(forKey: "replaykit_last_saved_path") ?? ""
    let protectPending =
      !pendingPath.isEmpty &&
      (pendingStatus == "saved_to_container" ||
        pendingStatus == "saving" ||
        pendingStatus == "requested")

    let sorted = mp4s.sorted { a, b in
      let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
      let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
      return da > db
    }
    for stale in sorted.dropFirst(keep) {
      if protectPending, stale.path == pendingPath {
        continue
      }
      try? fm.removeItem(at: stale)
    }
  }

  private func enqueuePendingVideo(_ sampleBuffer: CMSampleBuffer) {
    guard pendingVideoBuffers.count < maxPendingVideoBuffers else { return }
    guard let copy = Self.copyVideoSampleBufferDeep(sampleBuffer) else { return }
    pendingVideoBuffers.append(copy)
  }

  private func enqueueLiveVideo(_ sampleBuffer: CMSampleBuffer) {
    guard let copy = Self.copyVideoSampleBufferDeep(sampleBuffer) else { return }
    if liveVideoBacklog.count >= maxLiveVideoBacklog {
      liveVideoBacklog.removeFirst()
    }
    liveVideoBacklog.append(copy)
  }

  /// Deep-copies a ReplayKit video sample so pixel data survives after
  /// `processSampleBuffer` returns (shallow `CMSampleBufferCreateCopy` does not).
  private static func copyVideoSampleBufferDeep(_ sampleBuffer: CMSampleBuffer) -> CMSampleBuffer? {
    guard let imageBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
      var copy: CMSampleBuffer?
      guard CMSampleBufferCreateCopy(
        allocator: kCFAllocatorDefault,
        sampleBuffer: sampleBuffer,
        sampleBufferOut: &copy
      ) == noErr else { return nil }
      return copy
    }

    let width = CVPixelBufferGetWidth(imageBuffer)
    let height = CVPixelBufferGetHeight(imageBuffer)
    let pixelFormat = CVPixelBufferGetPixelFormatType(imageBuffer)
    var copyBuffer: CVPixelBuffer?
    let attrs: [String: Any] = [
      kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
    ]
    let createStatus = CVPixelBufferCreate(
      kCFAllocatorDefault,
      width,
      height,
      pixelFormat,
      attrs as CFDictionary,
      &copyBuffer
    )
    guard createStatus == kCVReturnSuccess, let copyBuffer else { return nil }

    CVPixelBufferLockBaseAddress(imageBuffer, .readOnly)
    CVPixelBufferLockBaseAddress(copyBuffer, [])
    defer {
      CVPixelBufferUnlockBaseAddress(copyBuffer, [])
      CVPixelBufferUnlockBaseAddress(imageBuffer, .readOnly)
    }

    let planeCount = CVPixelBufferGetPlaneCount(imageBuffer)
    if planeCount > 0 {
      for plane in 0..<planeCount {
        guard let src = CVPixelBufferGetBaseAddressOfPlane(imageBuffer, plane),
              let dst = CVPixelBufferGetBaseAddressOfPlane(copyBuffer, plane) else {
          return nil
        }
        let planeHeight = CVPixelBufferGetHeightOfPlane(imageBuffer, plane)
        let srcBytesPerRow = CVPixelBufferGetBytesPerRowOfPlane(imageBuffer, plane)
        let dstBytesPerRow = CVPixelBufferGetBytesPerRowOfPlane(copyBuffer, plane)
        let rowBytes = min(srcBytesPerRow, dstBytesPerRow)
        for row in 0..<planeHeight {
          memcpy(
            dst.advanced(by: row * dstBytesPerRow),
            src.advanced(by: row * srcBytesPerRow),
            rowBytes
          )
        }
      }
    } else {
      guard let src = CVPixelBufferGetBaseAddress(imageBuffer),
            let dst = CVPixelBufferGetBaseAddress(copyBuffer) else {
        return nil
      }
      let srcBytesPerRow = CVPixelBufferGetBytesPerRow(imageBuffer)
      let dstBytesPerRow = CVPixelBufferGetBytesPerRow(copyBuffer)
      let rowBytes = min(srcBytesPerRow, dstBytesPerRow)
      for row in 0..<height {
        memcpy(
          dst.advanced(by: row * dstBytesPerRow),
          src.advanced(by: row * srcBytesPerRow),
          rowBytes
        )
      }
    }

    var formatDescription: CMFormatDescription?
    guard CMVideoFormatDescriptionCreateForImageBuffer(
      allocator: kCFAllocatorDefault,
      imageBuffer: copyBuffer,
      formatDescriptionOut: &formatDescription
    ) == noErr,
      let formatDescription else {
      return nil
    }

    var timing = CMSampleTimingInfo(
      duration: CMSampleBufferGetDuration(sampleBuffer),
      presentationTimeStamp: CMSampleBufferGetPresentationTimeStamp(sampleBuffer),
      decodeTimeStamp: CMSampleBufferGetDecodeTimeStamp(sampleBuffer)
    )
    var sampleOut: CMSampleBuffer?
    guard CMSampleBufferCreateForImageBuffer(
      allocator: kCFAllocatorDefault,
      imageBuffer: copyBuffer,
      dataReady: true,
      makeDataReadyCallback: nil,
      refcon: nil,
      formatDescription: formatDescription,
      sampleTiming: &timing,
      sampleBufferOut: &sampleOut
    ) == noErr else {
      return nil
    }
    return sampleOut
  }

  private func flushPendingVideoIfNeeded() {
    guard let videoInput else { return }
    for buffer in pendingVideoBuffers {
      // Already deep-copied — do not copy again when encoder is briefly busy.
      let pts = CMSampleBufferGetPresentationTimeStamp(buffer)
      if appendVideoBuffer(buffer, to: videoInput) {
        lastWrittenPts = pts
        writtenFrameCount += 1
      } else if assetWriter?.status == .writing {
        if liveVideoBacklog.count >= maxLiveVideoBacklog {
          liveVideoBacklog.removeFirst()
        }
        liveVideoBacklog.append(buffer)
      }
      // If the writer failed (e.g. stale buffer historically), stop flushing.
      if assetWriter?.status == .failed { break }
    }
    pendingVideoBuffers.removeAll(keepingCapacity: false)
  }

  private func flushLiveVideoBacklog() {
    guard let videoInput, !liveVideoBacklog.isEmpty else { return }
    var remaining: [CMSampleBuffer] = []
    for buffer in liveVideoBacklog {
      let pts = CMSampleBufferGetPresentationTimeStamp(buffer)
      if appendVideoBuffer(buffer, to: videoInput) {
        lastWrittenPts = pts
        writtenFrameCount += 1
      } else {
        remaining.append(buffer)
      }
    }
    liveVideoBacklog = remaining
  }

  @discardableResult
  private func appendVideoBuffer(
    _ sampleBuffer: CMSampleBuffer,
    to videoInput: AVAssetWriterInput
  ) -> Bool {
    guard videoInput.isReadyForMoreMediaData else { return false }
    guard let writer = assetWriter, writer.status == .writing else { return false }

    if needsScaling, let adaptor = pixelBufferAdaptor {
      return appendScaledFrame(sampleBuffer, adaptor: adaptor)
    }
    return videoInput.append(sampleBuffer)
  }

  private func appendScaledFrame(
    _ sampleBuffer: CMSampleBuffer,
    adaptor: AVAssetWriterInputPixelBufferAdaptor
  ) -> Bool {
    guard let imageBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
      return false
    }
    let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
    let source = CIImage(cvPixelBuffer: imageBuffer)
    let scaleX = CGFloat(outputWidth) / max(source.extent.width, 1)
    let scaleY = CGFloat(outputHeight) / max(source.extent.height, 1)
    let scaled = source.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))

    var outputBuffer: CVPixelBuffer?
    if let pool = adaptor.pixelBufferPool {
      let status = CVPixelBufferPoolCreatePixelBuffer(
        kCFAllocatorDefault,
        pool,
        &outputBuffer
      )
      guard status == kCVReturnSuccess else { return false }
    } else {
      let attrs: [String: Any] = [
        kCVPixelBufferCGImageCompatibilityKey as String: true,
        kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
        kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
      ]
      let status = CVPixelBufferCreate(
        kCFAllocatorDefault,
        outputWidth,
        outputHeight,
        kCVPixelFormatType_32BGRA,
        attrs as CFDictionary,
        &outputBuffer
      )
      guard status == kCVReturnSuccess else { return false }
    }
    guard let outputBuffer else { return false }

    ciContext.render(
      scaled,
      to: outputBuffer,
      bounds: CGRect(x: 0, y: 0, width: outputWidth, height: outputHeight),
      colorSpace: CGColorSpaceCreateDeviceRGB()
    )
    return adaptor.append(outputBuffer, withPresentationTime: pts)
  }

  // MARK: - Audio

  private func handleAppAudio(_ sampleBuffer: CMSampleBuffer) {
    guard audioMode == .appAudioOnly else { return }
    guard videoConfigured, let writer = assetWriter, writer.status != .failed else { return }

    debug.recordAppAudioBufferReceived()
    configureAudioIfNeeded(with: sampleBuffer)
    guard audioConfigured, let audioInput else { return }

    if !isWriting {
      if let first = pendingVideoBuffers.first {
        sessionStartTime = CMSampleBufferGetPresentationTimeStamp(first)
      }
      startWritingSession()
    }
    guard isWriting else { return }
    flushLiveVideoBacklog()
    appendAudioBuffer(sampleBuffer, to: audioInput)
  }

  private func handleMicAudio(_ sampleBuffer: CMSampleBuffer) {
    guard audioMode == .micOnly else { return }
    guard videoConfigured, let writer = assetWriter, writer.status != .failed else { return }

    debug.recordMicAudioBufferReceived()
    configureAudioIfNeeded(with: sampleBuffer)
    guard audioConfigured, let audioInput else { return }

    if !isWriting {
      if let first = pendingVideoBuffers.first {
        sessionStartTime = CMSampleBufferGetPresentationTimeStamp(first)
      }
      startWritingSession()
    }
    guard isWriting else { return }
    flushLiveVideoBacklog()
    appendAudioBuffer(sampleBuffer, to: audioInput)
  }

  private func configureAudioIfNeeded(with sampleBuffer: CMSampleBuffer) {
    guard !audioConfigured, let writer = assetWriter, writer.status == .unknown else { return }
    guard let input = BroadcastAudioTrack.makeWriterInput(
      sampleBuffer: sampleBuffer,
      assetWriter: writer
    ) else { return }
    audioInput = input
    audioConfigured = true
    debug.recordAudioTrackConfigured()
  }

  private func appendAudioBuffer(_ sampleBuffer: CMSampleBuffer, to audioInput: AVAssetWriterInput) {
    guard audioInput.isReadyForMoreMediaData else {
      debug.recordAudioAppendNotReady()
      return
    }
    if audioInput.append(sampleBuffer) {
      debug.recordAudioAppendSuccess()
    } else {
      debug.recordAudioAppendFailed()
    }
  }

  // MARK: - Session / report

  private func startWritingSession() {
    guard !isWriting,
          let writer = assetWriter,
          let sessionStartTime,
          writer.status == .unknown else { return }

    writer.startWriting()
    guard writer.status == .writing else {
      // Leave isWriting false so a later retry / finish path can surface the error.
      return
    }
    writer.startSession(atSourceTime: sessionStartTime)
    isWriting = true
    debug.recordSessionStarted()
    flushPendingVideoIfNeeded()
    flushLiveVideoBacklog()
  }

  private func publishQualityReport(for url: URL) {
    let fileSize =
      (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?
      .int64Value ?? 0

    var measuredWidth = outputWidth
    var measuredHeight = outputHeight
    var duration = 0.0
    var measuredFps = 0.0
    var measuredBitrate = 0
    let asset = AVURLAsset(url: url)
    if let track = asset.tracks(withMediaType: .video).first {
      let size = track.naturalSize.applying(track.preferredTransform)
      let w = abs(Int(size.width.rounded()))
      let h = abs(Int(size.height.rounded()))
      if w > 0 { measuredWidth = w }
      if h > 0 { measuredHeight = h }
      duration = CMTimeGetSeconds(track.timeRange.duration)
      if duration > 0, writtenFrameCount > 0 {
        measuredFps = Double(writtenFrameCount) / duration
      }
      let rate = track.estimatedDataRate
      if rate > 0 {
        measuredBitrate = Int(rate)
      }
    }
    if measuredBitrate <= 0, duration > 0.5, fileSize > 0 {
      measuredBitrate = Int(Double(fileSize) * 8.0 / duration)
    }
    if measuredBitrate <= 0 {
      measuredBitrate = configuredBitrate
    }

    BroadcastQualitySettings.writeReport(
      width: measuredWidth,
      height: measuredHeight,
      bitrate: measuredBitrate,
      codec: configuredCodec,
      fps: measuredFps,
      fileSize: fileSize,
      duration: duration,
      preset: preset.rawValue,
      maxLongEdge: preset.maxLongEdge ?? max(measuredWidth, measuredHeight),
      requestedBitrate: configuredBitrate
    )
  }
}
