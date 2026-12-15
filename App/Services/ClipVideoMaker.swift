import Foundation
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
    /// One AVAssetWriter writes both tracks: the card once a second, and the audio re-encoded as AAC.
    static func makeVideo(audio: URL, card: CGImage) async throws -> URL {
        let output = audio.deletingPathExtension().appendingPathExtension("mp4")
        try? FileManager.default.removeItem(at: output)

        let asset = AVURLAsset(url: audio)
        let duration = try await asset.load(.duration)
        guard let audioSource = try await asset.loadTracks(withMediaType: .audio).first,
              let frame = pixelBuffer(from: card) else { throw MakeError.cannotWrite }

        let reader = try AVAssetReader(asset: asset)
        let audioOut = AVAssetReaderTrackOutput(track: audioSource, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM])
        guard reader.canAdd(audioOut) else { throw MakeError.cannotWrite }
        reader.add(audioOut)

        let writer = try AVAssetWriter(outputURL: output, fileType: .mp4)
        let videoIn = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: size, AVVideoHeightKey: size
        ])
        let audioIn = AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVNumberOfChannelsKey: 2,
            AVSampleRateKey: 44_100, AVEncoderBitRateKey: 128_000
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: videoIn, sourcePixelBufferAttributes: nil)
        guard writer.canAdd(videoIn), writer.canAdd(audioIn) else { throw MakeError.cannotWrite }
        writer.add(videoIn)
        writer.add(audioIn)
        guard writer.startWriting(), reader.startReading() else {
            throw writer.error ?? reader.error ?? MakeError.cannotWrite
        }
        writer.startSession(atSourceTime: .zero)

        try await writeFrames(frame, duration: duration, to: videoIn, adaptor: adaptor, writer: writer)
        try await copyAudio(from: audioOut, reader: reader, to: audioIn, writer: writer)

        writer.endSession(atSourceTime: duration)
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? MakeError.cannotWrite }
        return output
    }

    /// The card once a second, plus a last frame at the end, so every player shows it throughout.
    private static func writeFrames(_ frame: CVPixelBuffer, duration: CMTime, to input: AVAssetWriterInput,
                                    adaptor: AVAssetWriterInputPixelBufferAdaptor, writer: AVAssetWriter) async throws {
        var times = (0...Int(duration.seconds.rounded(.down))).map { CMTime(value: CMTimeValue($0), timescale: 1) }
        let last = CMTimeSubtract(duration, CMTime(value: 1, timescale: 30))
        if let previous = times.last, last > previous { times.append(last) }
        for time in times {
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
            guard adaptor.append(frame, withPresentationTime: time) else { throw writer.error ?? MakeError.cannotWrite }
        }
        input.markAsFinished()
    }

    private static func copyAudio(from output: AVAssetReaderTrackOutput, reader: AVAssetReader,
                                  to input: AVAssetWriterInput, writer: AVAssetWriter) async throws {
        while let sample = output.copyNextSampleBuffer() {
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
            guard input.append(sample) else { throw writer.error ?? MakeError.cannotWrite }
        }
        input.markAsFinished()
        if reader.status == .failed { throw reader.error ?? MakeError.cannotWrite }
    }

    private static func pixelBuffer(from image: CGImage) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        let attributes = [kCVPixelBufferCGImageCompatibilityKey: true,
                          kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary
        guard CVPixelBufferCreate(kCFAllocatorDefault, size, size, kCVPixelFormatType_32BGRA,
                                  attributes, &buffer) == kCVReturnSuccess, let buffer else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer), width: size, height: size, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
        return buffer
    }
}
