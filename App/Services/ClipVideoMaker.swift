import AVFoundation
import CoreGraphics
import CoreVideo

/// Turns an audio clip into a short square video showing a card (note, transcript, episode),
/// because messaging apps such as WhatsApp drop text sent alongside an audio file but keep a
/// video whole.
enum ClipVideoMaker {
    enum MakeError: LocalizedError {
        case cannotWrite

        var errorDescription: String? { "The clip video couldn't be made." }
    }

    static let size = 1080

    /// Writes `<audio name>.mp4` next to the audio file: the card for the whole length, with the audio.
    static func makeVideo(audio: URL, card: CGImage) async throws -> URL {
        let duration = try await AVURLAsset(url: audio).load(.duration)
        let silent = audio.deletingPathExtension().appendingPathExtension("card.mp4")
        let output = audio.deletingPathExtension().appendingPathExtension("mp4")
        try? FileManager.default.removeItem(at: silent)
        try? FileManager.default.removeItem(at: output)
        defer { try? FileManager.default.removeItem(at: silent) }

        try await writeStill(card, duration: duration, to: silent)
        try await combine(video: silent, audio: audio, duration: duration, into: output)
        return output
    }

    /// A video track that shows one picture from start to end.
    private static func writeStill(_ image: CGImage, duration: CMTime, to url: URL) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: size,
            AVVideoHeightKey: size
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: size,
            kCVPixelBufferHeightKey as String: size
        ])
        guard writer.canAdd(input) else { throw MakeError.cannotWrite }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? MakeError.cannotWrite }
        writer.startSession(atSourceTime: .zero)

        guard let buffer = pixelBuffer(from: image) else { throw MakeError.cannotWrite }
        // The same frame at the start and just before the end, so players show it throughout.
        let end = CMTimeSubtract(duration, CMTime(value: 1, timescale: 30))
        for time in [CMTime.zero, CMTimeMaximum(end, CMTime(value: 1, timescale: 30))] {
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(10)) }
            guard adaptor.append(buffer, withPresentationTime: time) else { throw writer.error ?? MakeError.cannotWrite }
        }
        input.markAsFinished()
        writer.endSession(atSourceTime: duration)
        await writer.finishWriting()
        if writer.status != .completed { throw writer.error ?? MakeError.cannotWrite }
    }

    /// Puts the picture track and the audio track together in one .mp4.
    private static func combine(video: URL, audio: URL, duration: CMTime, into output: URL) async throws {
        let composition = AVMutableComposition()
        let range = CMTimeRange(start: .zero, duration: duration)
        guard let videoSource = try await AVURLAsset(url: video).loadTracks(withMediaType: .video).first,
              let audioSource = try await AVURLAsset(url: audio).loadTracks(withMediaType: .audio).first,
              let videoTrack = composition.addMutableTrack(withMediaType: .video,
                                                           preferredTrackID: kCMPersistentTrackID_Invalid),
              let audioTrack = composition.addMutableTrack(withMediaType: .audio,
                                                           preferredTrackID: kCMPersistentTrackID_Invalid)
        else { throw MakeError.cannotWrite }
        let videoLength = try await videoSource.load(.timeRange).duration
        try videoTrack.insertTimeRange(CMTimeRange(start: .zero, duration: CMTimeMinimum(videoLength, duration)),
                                       of: videoSource, at: .zero)
        try audioTrack.insertTimeRange(range, of: audioSource, at: .zero)

        guard let session = AVAssetExportSession(asset: composition,
                                                 presetName: AVAssetExportPresetHighestQuality) else {
            throw MakeError.cannotWrite
        }
        try await session.export(to: output, as: .mp4)
    }

    private static func pixelBuffer(from image: CGImage) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        let attributes = [kCVPixelBufferCGImageCompatibilityKey: true,
                          kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary
        guard CVPixelBufferCreate(kCFAllocatorDefault, size, size, kCVPixelFormatType_32ARGB,
                                  attributes, &buffer) == kCVReturnSuccess, let buffer else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer), width: size, height: size, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
        ) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
        return buffer
    }
}
