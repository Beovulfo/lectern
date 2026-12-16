import AVFoundation
import PlayerCore
import Speech

/// Picks the language a recording is transcribed in. Apple's speech recognition must be told the
/// language. Episodes use the person's choice (English unless they pick another). Voice notes,
/// and episodes set to Automatic, are heard in each of the person's languages (up to three, from
/// Settings › Language & Region) and the one the recogniser is most confident in wins.
/// The recogniser's confidence isn't comparable across languages, so on long recordings, judged
/// on their first seconds, Automatic can pick the wrong one; that's why English is the default.
enum SpeechLanguage {
    struct Attempt {
        let locale: Locale
        let text: String
        let confidence: Double
    }

    /// The person's languages that can be transcribed on the device, most preferred first.
    static func candidates() async -> [Locale] {
        var locales: [Locale] = []
        let preferred = LanguagePick.candidates(preferred: Locale.preferredLanguages + [Locale.current.identifier])
        for identifier in preferred {
            guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: identifier)),
                  !locales.contains(where: { $0.language.languageCode == locale.language.languageCode })
            else { continue }
            locales.append(locale)
        }
        return locales
    }

    /// Transcribes a short recording, such as a voice note, in the language it was spoken in.
    static func bestTranscript(of file: URL) async -> Attempt? {
        await best(of: file, in: candidates())
    }

    /// The language of a long recording, judged on its first `seconds` only.
    static func detect(in file: URL, sampleSeconds seconds: TimeInterval = 20) async -> Locale? {
        let locales = await candidates()
        guard locales.count > 1 else { return locales.first }
        guard let sample = try? excerpt(of: file, seconds: seconds) else { return locales.first }
        defer { try? FileManager.default.removeItem(at: sample) }
        return await best(of: sample, in: locales)?.locale ?? locales.first
    }

    /// The language to transcribe an episode in, for the person's choice in Settings.
    static func locale(for choice: TranscriptLanguage, of file: URL) async -> Locale? {
        switch choice {
        case .english:
            let english = TranscriptLanguage.englishIdentifier(preferred: Locale.preferredLanguages)
            if let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: english)) {
                return locale
            }
            return await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en-US"))
        case .automatic:
            return await detect(in: file)
        case .fixed(let identifier):
            return await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: identifier))
        }
    }

    /// Every language that can be transcribed on this iPhone, by name.
    static func supportedLanguages() async -> [Locale] {
        let names = Locale.current
        return await SpeechTranscriber.supportedLocales.sorted {
            (names.localizedString(forIdentifier: $0.identifier) ?? $0.identifier)
                .localizedStandardCompare(names.localizedString(forIdentifier: $1.identifier) ?? $1.identifier)
                == .orderedAscending
        }
    }

    /// Downloads the speech model for a transcriber's language, once.
    static func install(_ transcriber: SpeechTranscriber) async throws {
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await request.downloadAndInstall()
        }
    }

    // MARK: Attempts

    private static func best(of file: URL, in locales: [Locale]) async -> Attempt? {
        var attempts: [Attempt] = []
        for locale in locales {
            if let attempt = try? await attempt(file, in: locale) { attempts.append(attempt) }
        }
        return LanguagePick.best(attempts.map { ($0.confidence, $0.text.count) }).map { attempts[$0] }
    }

    private static func attempt(_ file: URL, in locale: Locale) async throws -> Attempt {
        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [],
                                            attributeOptions: [.transcriptionConfidence])
        try await install(transcriber)
        let audio = try AVAudioFile(forReading: file)
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        async let rated = rate(transcriber)
        if let last = try await analyzer.analyzeSequence(from: audio) {
            try await analyzer.finalizeAndFinish(through: last)
        } else {
            await analyzer.cancelAndFinishNow()
        }
        let rating = try await rated
        return Attempt(locale: locale, text: rating.text.trimmingCharacters(in: .whitespacesAndNewlines),
                       confidence: rating.characters > 0 ? rating.weighted / Double(rating.characters) : 0)
    }

    private struct Rating {
        let text: String
        let weighted: Double
        let characters: Int
    }

    /// The text, plus each stretch's confidence weighted by its length.
    private static func rate(_ transcriber: SpeechTranscriber) async throws -> Rating {
        var text = ""
        var weighted = 0.0
        var characters = 0
        for try await result in transcriber.results where result.isFinal {
            text += String(result.text.characters)
            for run in result.text.runs {
                guard let confidence = run.transcriptionConfidence else { continue }
                let length = result.text[run.range].characters.count
                weighted += confidence * Double(length)
                characters += length
            }
        }
        return Rating(text: text, weighted: weighted, characters: characters)
    }

    /// The first `seconds` of an audio file, written to a temporary file.
    private static func excerpt(of url: URL, seconds: TimeInterval) throws -> URL {
        let source = try AVAudioFile(forReading: url)
        let format = source.processingFormat
        let frames = AVAudioFrameCount(min(Double(source.length), seconds * format.sampleRate))
        guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try source.read(into: buffer, frameCount: frames)
        let output = FileManager.default.temporaryDirectory.appending(path: "lectern-sample-\(UUID().uuidString).caf")
        // Written and closed inside this scope, so it is complete before it is read.
        do {
            let destination = try AVAudioFile(forWriting: output, settings: format.settings,
                                              commonFormat: format.commonFormat, interleaved: format.isInterleaved)
            try destination.write(from: buffer)
        }
        return output
    }
}
