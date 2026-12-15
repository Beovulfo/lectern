import AVFoundation
import PlayerCore
import SwiftUI

/// The player's centrepiece: the shape of the audio around the playhead, read from the file in
/// 30-second pieces, plus the transcript line being spoken when the episode has a .srt or .vtt.
/// It only redraws when the playhead moves (twice a second while playing), so it costs next to nothing.
struct WaveformView: View {
    let player: AudioPlayer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var chunks: [Int: [Float]] = [:]
    @State private var cues: [TranscriptCue] = []

    private static let barCount = 41
    /// The playhead sits a quarter of the way in: a little of what was said, more of what's coming.
    private static let playheadIndex = 10
    private static let maxBarHeight: CGFloat = 150

    var body: some View {
        let time = player.currentTime
        let url = player.currentChapter?.url
        VStack(spacing: 20) {
            HStack(alignment: .center, spacing: 3) {
                ForEach(0..<Self.barCount, id: \.self) { index in
                    let offset = index - Self.playheadIndex
                    let barTime = time + Double(offset) / AudioLevels.perSecond
                    Capsule()
                        .fill(offset <= 0 ? Theme.accent : Theme.inkSubtle.opacity(0.45))
                        .frame(width: 4, height: max(4, CGFloat(level(at: barTime)) * Self.maxBarHeight))
                        // Nothing before the start or after the end of the chapter.
                        .opacity(barTime < 0 || barTime > player.duration ? 0 : 1)
                }
            }
            .frame(height: Self.maxBarHeight)
            .animation(reduceMotion ? nil : .linear(duration: 0.5), value: time)

            Text(cues.first { $0.start <= time && time < $0.end }?.text ?? " ")
                .font(.callout)
                .foregroundStyle(Theme.inkMuted)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
                .frame(maxWidth: .infinity)
                .animation(.easeInOut(duration: 0.2), value: time)
        }
        .accessibilityHidden(true)
        .task(id: url) {
            chunks = [:]
            cues = url.map(Self.loadTranscript) ?? []
        }
        .task(id: ChunkRequest(url: url, chunk: AudioLevels.chunk(for: time))) {
            guard let url else { return }
            let chunk = AudioLevels.chunk(for: time)
            // The piece being played and the next one, so the bars never run out.
            for index in [chunk, chunk + 1] where chunks[index] == nil {
                chunks[index] = await AudioLevels.load(url: url, chunk: index)
            }
        }
    }

    private func level(at time: TimeInterval) -> Float {
        guard time >= 0 else { return 0 }
        let chunk = AudioLevels.chunk(for: time)
        let index = Int((time - Double(chunk) * AudioLevels.chunkSeconds) * AudioLevels.perSecond)
        guard let levels = chunks[chunk], levels.indices.contains(index) else { return 0 }
        return levels[index]
    }

    /// "03 Memory.vtt" or "03 Memory.srt" next to "03 Memory.mp3".
    private static func loadTranscript(for audio: URL) -> [TranscriptCue] {
        for url in ClipTranscript.sidecarURLs(forEpisodeAt: audio) {
            if let text = try? String(contentsOf: url, encoding: .utf8) { return TranscriptParser.parse(text) }
        }
        return []
    }

    private struct ChunkRequest: Equatable {
        let url: URL?
        let chunk: Int
    }
}

/// Loudness of an audio file, eight values a second, read 30 seconds at a time at 8 kHz mono.
enum AudioLevels {
    static let perSecond: Double = 8
    static let chunkSeconds: Double = 30
    private static let sampleRate: Double = 8000

    static func chunk(for time: TimeInterval) -> Int { max(Int(time / chunkSeconds), 0) }

    static func load(url: URL, chunk: Int) async -> [Float] {
        await Task.detached(priority: .utility) { await read(url: url, chunk: chunk) }.value
    }

    private static func read(url: URL, chunk: Int) async -> [Float] {
        let asset = AVURLAsset(url: url)
        guard let track = try? await asset.loadTracks(withMediaType: .audio).first,
              let reader = try? AVAssetReader(asset: asset) else { return [] }
        reader.timeRange = CMTimeRange(start: CMTime(seconds: Double(chunk) * chunkSeconds, preferredTimescale: 600),
                                       duration: CMTime(seconds: chunkSeconds, preferredTimescale: 600))
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1
        ])
        guard reader.canAdd(output) else { return [] }
        reader.add(output)
        guard reader.startReading() else { return [] }

        let samplesPerLevel = Int(sampleRate / perSecond)
        var levels: [Float] = []
        var sumOfSquares: Float = 0
        var count = 0
        while let buffer = output.copyNextSampleBuffer(), let block = CMSampleBufferGetDataBuffer(buffer) {
            var length = 0
            var pointer: UnsafeMutablePointer<CChar>?
            guard CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil,
                                              totalLengthOut: &length, dataPointerOut: &pointer) == noErr,
                  let pointer else { continue }
            pointer.withMemoryRebound(to: Int16.self, capacity: length / 2) { samples in
                for index in 0..<(length / 2) {
                    let sample = Float(samples[index]) / Float(Int16.max)
                    sumOfSquares += sample * sample
                    count += 1
                    if count == samplesPerLevel {
                        levels.append(normalized(rms: (sumOfSquares / Float(count)).squareRoot()))
                        sumOfSquares = 0
                        count = 0
                    }
                }
            }
        }
        return levels
    }

    /// Decibels mapped to 0…1, from -50 dB (silence) to 0 dB.
    private static func normalized(rms: Float) -> Float {
        guard rms > 0 else { return 0 }
        return min(max((20 * log10(rms) + 50) / 50, 0), 1)
    }
}
