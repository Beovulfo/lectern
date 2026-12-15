import AVFoundation
import Foundation
import Observation
import PlayerCore
import Speech

/// Transcribes an episode on the iPhone, only when asked, and saves the result as a .vtt next to
/// the audio so it is done once. To spare the battery it runs one episode at a time, at low
/// priority, and stops when Lectern leaves the screen or Low Power Mode turns on.
@MainActor
@Observable
final class EpisodeTranscriber {
    /// The episode being transcribed, if any.
    private(set) var working: URL?
    /// 0…1 through the episode being transcribed.
    private(set) var progress: Double = 0
    /// Goes up each time a transcript is saved, so views that show one load it again.
    private(set) var savedCount = 0
    var errorMessage: String?

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var powerObserver: NSObjectProtocol?

    init() {
        powerObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                if ProcessInfo.processInfo.isLowPowerModeEnabled { self?.stop() }
            }
        }
    }

    func transcribe(_ audio: URL, duration: TimeInterval) {
        guard task == nil else { return }
        guard !ProcessInfo.processInfo.isLowPowerModeEnabled else {
            errorMessage = "Transcribing takes a lot of power, so it waits until Low Power Mode is off."
            return
        }
        working = audio
        progress = 0
        task = Task(priority: .utility) { [weak self] in
            do {
                let words = try await Self.words(in: audio, duration: duration) { value in
                    self?.progress = value
                }
                try Task.checkCancellation()
                try Self.save(TranscriptBuilder.webVTT(TranscriptBuilder.cues(from: words)), nextTo: audio)
                self?.savedCount += 1
            } catch is CancellationError {
                // Stopped by the person, the background or Low Power Mode: nothing to report.
            } catch {
                self?.errorMessage = (error as? LocalizedError)?.errorDescription ?? "Couldn't transcribe this episode."
            }
            self?.working = nil
            self?.task = nil
        }
    }

    func stop() {
        task?.cancel()
    }

    // MARK: Work

    enum TranscribeError: LocalizedError {
        case language, model, empty

        var errorDescription: String? {
            switch self {
            case .language: "Your iPhone's language can't be transcribed on the device yet."
            case .model: "The speech model for your language couldn't be downloaded. Check the connection and try again."
            case .empty: "No speech was found in this episode."
            }
        }
    }

    /// Every recognised word with its time. Speech assets download once, the first time.
    private nonisolated static func words(
        in audio: URL, duration: TimeInterval, onProgress: @escaping @MainActor (Double) -> Void
    ) async throws -> [TimedWord] {
        guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale.current) else {
            throw TranscribeError.language
        }
        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [],
                                            attributeOptions: [.audioTimeRange])
        do {
            if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
                try await request.downloadAndInstall()
            }
        } catch {
            throw TranscribeError.model
        }
        let file = try AVAudioFile(forReading: audio)
        let analyzer = SpeechAnalyzer(modules: [transcriber])

        let words = try await withTaskCancellationHandler {
            async let collected = collect(transcriber, duration: duration, onProgress: onProgress)
            if let last = try await analyzer.analyzeSequence(from: file) {
                try await analyzer.finalizeAndFinish(through: last)
            } else {
                await analyzer.cancelAndFinishNow()
            }
            return try await collected
        } onCancel: {
            Task { await analyzer.cancelAndFinishNow() }
        }
        guard !words.isEmpty else { throw TranscribeError.empty }
        return words
    }

    /// Reads finished results as they come. Some come with a time for each word, others with one
    /// time for the whole phrase; those are spread over it.
    private nonisolated static func collect(
        _ transcriber: SpeechTranscriber, duration: TimeInterval, onProgress: @escaping @MainActor (Double) -> Void
    ) async throws -> [TimedWord] {
        var words: [TimedWord] = []
        for try await result in transcriber.results where result.isFinal {
            let runs = result.text.runs
            if runs.allSatisfy({ $0.audioTimeRange != nil }) {
                for run in runs {
                    guard let range = run.audioTimeRange else { continue }
                    let text = String(result.text[run.range].characters).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !text.isEmpty {
                        words.append(TimedWord(text: text, start: range.start.seconds, end: range.end.seconds))
                    }
                }
            } else {
                words += TranscriptBuilder.words(in: String(result.text.characters),
                                                 from: result.range.start.seconds, to: result.range.end.seconds)
            }
            if duration > 0, let end = words.last?.end {
                let value = min(end / duration, 1)
                await onProgress(value)
            }
        }
        return words
    }

    /// Writes "Episode.vtt" next to "Episode.mp3", never over a transcript that is already there.
    private nonisolated static func save(_ vtt: String, nextTo audio: URL) throws {
        guard let target = ClipTranscript.sidecarURLs(forEpisodeAt: audio).first,
              !FileManager.default.fileExists(atPath: target.path) else { return }
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forReplacing, error: &coordinationError) { url in
            do {
                try vtt.write(to: url, atomically: true, encoding: .utf8)
            } catch {
                writeError = error
            }
        }
        if let error = coordinationError ?? writeError { throw error }
    }
}
