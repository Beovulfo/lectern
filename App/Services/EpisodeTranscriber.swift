import AVFoundation
import Foundation
import Observation
import PlayerCore
import Speech

/// Transcribes an episode on the iPhone and saves the result (see `TranscriptFiles`) so it is
/// done once. To spare the battery it runs one episode at a time, at low priority, and stops when
/// Low Power Mode turns on. Leaving the app doesn't stop it: throwing away half-done work and
/// starting over later would cost more than finishing it.
@MainActor
@Observable
final class EpisodeTranscriber {
    /// The episode being transcribed, if any.
    private(set) var working: URL?
    /// 0…1 through the episode being transcribed.
    private(set) var progress: Double = 0
    /// Goes up each time a transcript is saved, so views that show one load it again.
    private(set) var savedCount = 0
    /// Episodes already tried automatically (finished, failed or stopped by the person),
    /// so automatic transcription never repeats work.
    private(set) var triedAutomatically: Set<URL> = []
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

    /// `automatic` runs stay quiet: no alerts, and each episode is tried once.
    /// `replacing`: transcribe again even though a transcript exists, and replace it.
    func transcribe(_ audio: URL, duration: TimeInterval, language: TranscriptLanguage,
                    automatic: Bool = false, replacing: Bool = false) {
        guard task == nil else { return }
        guard !ProcessInfo.processInfo.isLowPowerModeEnabled else {
            if !automatic { errorMessage = "Transcribing takes a lot of power, so it waits until Low Power Mode is off." }
            return
        }
        working = audio
        progress = 0
        task = Task(priority: .utility) { [weak self] in
            do {
                let (words, locale) = try await Self.words(in: audio, language: language, duration: duration) { value in
                    self?.progress = value
                }
                try Task.checkCancellation()
                let vtt = TranscriptBuilder.webVTT(TranscriptBuilder.cues(from: words), language: locale.identifier)
                try TranscriptFiles.save(vtt, for: audio, replacing: replacing)
                self?.savedCount += 1
                if automatic { self?.triedAutomatically.insert(audio) }
            } catch is CancellationError {
                // Stopped by Low Power Mode: tried again when it plays later.
            } catch {
                if automatic {
                    self?.triedAutomatically.insert(audio)
                } else {
                    self?.errorMessage = (error as? LocalizedError)?.errorDescription ?? "Couldn't transcribe this episode."
                }
            }
            self?.working = nil
            self?.task = nil
        }
    }

    /// `byPerson`: the Stop button. That episode then isn't started again automatically.
    func stop(byPerson: Bool = false) {
        if byPerson, let working { triedAutomatically.insert(working) }
        task?.cancel()
    }

    // MARK: Work

    enum TranscribeError: LocalizedError {
        case language, model, empty

        var errorDescription: String? {
            switch self {
            case .language: "This language can't be transcribed on the iPhone yet."
            case .model: "The speech model for your language couldn't be downloaded. Check the connection and try again."
            case .empty: "No speech was found in this episode."
            }
        }
    }

    /// Every recognised word with its time, and the language heard. Speech assets download once,
    /// the first time.
    private nonisolated static func words(
        in audio: URL, language: TranscriptLanguage, duration: TimeInterval,
        onProgress: @escaping @MainActor (Double) -> Void
    ) async throws -> ([TimedWord], Locale) {
        guard let locale = await SpeechLanguage.locale(for: language, of: audio) else {
            throw TranscribeError.language
        }
        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [],
                                            attributeOptions: [.audioTimeRange])
        do {
            try await SpeechLanguage.install(transcriber)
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
        return (words, locale)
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
}
