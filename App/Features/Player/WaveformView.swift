import AVFoundation
import PlayerCore
import SwiftUI

/// The player's centrepiece. With a transcript (.vtt or .srt next to the episode) it shows the
/// lines being spoken; without one, the shape of the audio around the playhead, read from the
/// file in 30-second pieces, and an offer to transcribe the episode on the iPhone.
struct WaveformView: View {
    let player: AudioPlayer
    @Environment(EpisodeTranscriber.self) private var transcriber
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var chunks: [Int: [Float]] = [:]
    @State private var cues: [TranscriptCue] = []
    @State private var timeReported = Date.now
    @State private var loadedURL: URL?
    @AppStorage(AutoTranscribeSetting.key) private var autoTranscribe = true
    @State private var confirmsTranscribeAgain = false
    @State private var showsTopicMaker = false

    private static let maxBarHeight: CGFloat = 150

    var body: some View {
        let time = player.currentTime
        let url = player.currentChapter?.url
        Group {
            if let prompt = player.quiz.prompt {
                QuizTurnCard(prompt: prompt, handsFree: player.quizMode == .handsFree)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            } else if player.quiz.showsResults {
                QuizResultsCard().transition(.opacity)
            } else if cues.isEmpty {
                waves(time: time, url: url)
            } else {
                transcript(time: time, url: url)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: player.quiz.prompt?.id)
        .animation(.easeInOut(duration: 0.3), value: player.quiz.showsResults)
        .task(id: TranscriptKey(url: url, saved: transcriber.savedCount,
                                playing: player.isPlaying, lengthKnown: player.duration > 0)) {
            if url != loadedURL {
                chunks = [:]
                loadedURL = url
            }
            cues = url.map(Self.loadTranscript) ?? []
            startAutomaticTranscription(of: url)
        }
        .task(id: ChunkRequest(url: cues.isEmpty ? url : nil, chunk: AudioLevels.chunk(for: time))) {
            // No waves to draw while the transcript shows, so nothing is read from the file.
            guard let url, cues.isEmpty else { return }
            let chunk = AudioLevels.chunk(for: time)
            // The piece being played and the next one, so the bars never run out.
            for index in [chunk, chunk + 1] where chunks[index] == nil {
                chunks[index] = await AudioLevels.load(url: url, chunk: index)
            }
        }
        .alert("Couldn't transcribe", isPresented: .constant(transcriber.errorMessage != nil)) {
            Button("OK") { transcriber.errorMessage = nil }
        } message: {
            Text(transcriber.errorMessage ?? "")
        }
    }

    private func waves(time: TimeInterval, url: URL?) -> some View {
        VStack(spacing: 20) {
            // The player reports the time twice a second; in between, the bars slide on from the last
            // report at 30 frames a second, drawn as one Canvas. Paused, nothing redraws.
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || !player.isPlaying)) { frame in
                let elapsed = min(max(frame.date.timeIntervalSince(timeReported), 0), 0.6)
                let shown = player.isPlaying && !reduceMotion ? time + elapsed * Double(player.rate) : time
                WaveBars(time: shown, duration: player.duration, level: level(at:))
            }
            .frame(height: Self.maxBarHeight)
            .onChange(of: time) { timeReported = .now }
            .accessibilityHidden(true)

            transcribeControl(url: url)
                .frame(height: 44)
        }
    }

    /// The lines being spoken. Touch and hold to transcribe the episode again, for example
    /// after picking another language; it keeps showing the old lines until the new ones are ready.
    private func transcript(time: TimeInterval, url: URL?) -> some View {
        VStack(spacing: 8) {
            TranscriptLinesView(cues: cues, time: time, onMakeTopics: { showsTopicMaker = true })
                .contextMenu {
                    if url != nil {
                        Button("Transcribe Again", systemImage: "arrow.clockwise") { confirmsTranscribeAgain = true }
                            .disabled(transcriber.working != nil)
                        Button(player.markers.isEmpty ? "Make Topics with Your AI" : "Make New Topics with Your AI",
                               systemImage: "sparkles") { showsTopicMaker = true }
                    }
                }
                .sheet(isPresented: $showsTopicMaker) {
                    if let current = player.currentChapter {
                        TopicMakerView(audio: current.url, episodeTitle: current.chapter.displayTitle,
                                       duration: player.duration)
                    }
                }
            if let url, transcriber.working == url {
                progressRow.frame(height: 44)
            }
        }
        .confirmationDialog("Transcribe this episode again?", isPresented: $confirmsTranscribeAgain,
                            titleVisibility: .visible) {
            Button("Transcribe in \(TranscriptLanguageSetting.label(for: language))") {
                guard let url else { return }
                transcriber.transcribe(url, duration: player.duration, language: language, replacing: true)
            }
        } message: {
            Text("The new transcript replaces the one you see now. Change the language in Appearance › Transcripts.")
        }
    }

    private var language: TranscriptLanguage { TranscriptLanguageSetting.current }

    private var progressRow: some View {
        HStack(spacing: 12) {
            ProgressView(value: transcriber.progress)
                .tint(Theme.accent)
                .frame(width: 120)
            Text("Transcribing \(Int(transcriber.progress * 100))%")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(Theme.inkSubtle)
            Button("Stop", systemImage: "stop.circle") { transcriber.stop(byPerson: true) }
                .labelStyle(.iconOnly)
                .foregroundStyle(Theme.inkMuted)
        }
    }

    /// Nothing runs until the person asks: a button, then progress with a way to stop.
    @ViewBuilder
    private func transcribeControl(url: URL?) -> some View {
        if let url, transcriber.working == url {
            progressRow
        } else if let url {
            Button("Transcribe this episode", systemImage: "captions.bubble") {
                transcriber.transcribe(url, duration: player.duration, language: language)
            }
            .font(.footnote)
            .foregroundStyle(Theme.inkSubtle)
            .disabled(transcriber.working != nil)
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
        TranscriptFiles.cues(for: audio)
    }

    private struct TranscriptKey: Equatable {
        let url: URL?
        let saved: Int
        let playing: Bool
        let lengthKnown: Bool
    }

    /// Short episodes without a transcript file are transcribed while they play, once.
    private func startAutomaticTranscription(of url: URL?) {
        guard let url else { return }
        let situation = AutoTranscribe.Situation(
            enabled: autoTranscribe, isPlaying: player.isPlaying, duration: player.duration,
            hasTranscript: !cues.isEmpty || TranscriptFiles.hasPlainText(for: url),
            lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
            alreadyTried: transcriber.triedAutomatically.contains(url), busy: transcriber.working != nil
        )
        if AutoTranscribe.shouldStart(situation) {
            transcriber.transcribe(url, duration: player.duration, language: language, automatic: true)
        }
    }

    private struct ChunkRequest: Equatable {
        let url: URL?
        let chunk: Int
    }
}

/// The bars around the playhead, drawn in one Canvas.
private struct WaveBars: View {
    let time: TimeInterval
    let duration: TimeInterval
    let level: (TimeInterval) -> Float

    private static let barCount = 41
    private static let barWidth: CGFloat = 4
    private static let spacing: CGFloat = 3
    /// Each step out from the middle shows the voice this much earlier, so loudness ripples outwards.
    private static let delayPerBar: TimeInterval = 0.05

    var body: some View {
        Canvas { context, size in
            let step = Self.barWidth + Self.spacing
            let left = (size.width - step * CGFloat(Self.barCount) + Self.spacing) / 2
            let middle = Self.barCount / 2
            for index in 0..<Self.barCount {
                let distance = abs(index - middle)
                let barTime = time - Double(distance) * Self.delayPerBar
                guard barTime >= 0, barTime <= duration else { continue }
                // Taller in the middle, lower towards the edges, all following the voice volume.
                let shape = 1 - CGFloat(distance) / CGFloat(middle + 1) * 0.6
                let height = max(4, CGFloat(smoothedLevel(at: barTime)) * shape * size.height)
                let rect = CGRect(x: left + CGFloat(index) * step, y: (size.height - height) / 2,
                                  width: Self.barWidth, height: height)
                let fade = 1 - Double(distance) / Double(middle + 1) * 0.7
                context.fill(Capsule().path(in: rect), with: .color(Theme.accent.opacity(fade)))
            }
        }
    }

    /// The voice volume averaged over the last 0.4 s, so bars rise and fall calmly instead of shaking.
    private func smoothedLevel(at time: TimeInterval) -> Float {
        let samples = 8
        var sum: Float = 0
        for sample in 0..<samples {
            sum += interpolatedLevel(at: time - Double(sample) * 0.05)
        }
        return sum / Float(samples)
    }

    private func interpolatedLevel(at time: TimeInterval) -> Float {
        let position = max(time, 0) * AudioLevels.perSecond
        let fraction = Float(position - position.rounded(.down))
        let before = level(position.rounded(.down) / AudioLevels.perSecond)
        let after = level((position.rounded(.down) + 1) / AudioLevels.perSecond)
        return before + (after - before) * fraction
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
