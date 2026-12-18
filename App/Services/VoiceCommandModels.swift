import AVFoundation
import Observation
import Speech

/// The speech models the voice commands ("save", "try again", "skip") are heard with. A language
/// whose model isn't on the phone can't be listened in, so they are fetched as soon as Recall or
/// Lectern mode is picked; if the first pause comes before they are ready, the pause says so on
/// screen and out loud ("one moment"), and the mic opens once they are (Toni, 2026-12-18).
@MainActor
@Observable
final class VoiceCommandModels {
    static let shared = VoiceCommandModels()

    /// A model is downloading now.
    private(set) var isDownloading = false
    @ObservationIgnored private var checked = false
    @ObservationIgnored private let voice = AVSpeechSynthesizer()

    /// Fetches any missing model, once per launch.
    func prepare() async {
        guard !checked else { return }
        checked = true
        var missing: [SpeechTranscriber] = []
        for locale in await LiveCapture.languages() {
            let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [],
                                                reportingOptions: [.volatileResults], attributeOptions: [])
            if case .installed = await AssetInventory.status(forModules: [transcriber]) { continue }
            missing.append(transcriber)
        }
        guard !missing.isEmpty else { return }
        isDownloading = true
        for transcriber in missing { try? await SpeechLanguage.install(transcriber) }
        isDownloading = false
    }

    /// At a pause while a model downloads: says "one moment" (heard in AirPods), then waits until
    /// it's ready, up to a minute, or until `stillWanted` turns false (the pause was skipped).
    func waitIfDownloading(stillWanted: () -> Bool) async {
        guard isDownloading else { return }
        let words = AVSpeechUtterance(string: "One moment. Getting voice commands ready.")
        words.rate = AVSpeechUtteranceDefaultSpeechRate
        voice.speak(words)
        let deadline = Date.now.addingTimeInterval(60)
        while isDownloading, stillWanted(), Date.now < deadline {
            try? await Task.sleep(for: .milliseconds(500))
        }
    }
}
