import AVFoundation
import Speech

/// Turns a recorded voice note into text on the device with Apple's speech recognition.
enum NoteTranscriber {
    /// The transcript, or nil when the phone's language is not supported or nothing was said.
    static func transcribe(fileAt url: URL) async -> String? {
        do {
            guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale.current) else {
                return nil
            }
            let transcriber = SpeechTranscriber(locale: locale, preset: .transcription)
            if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
                try await request.downloadAndInstall()
            }

            async let text = transcriber.results.reduce(into: "") { partial, result in
                partial += String(result.text.characters)
            }

            let file = try AVAudioFile(forReading: url)
            let analyzer = SpeechAnalyzer(modules: [transcriber])
            if let lastSample = try await analyzer.analyzeSequence(from: file) {
                try await analyzer.finalizeAndFinish(through: lastSample)
            } else {
                await analyzer.cancelAndFinishNow()
            }

            let transcript = try await text.trimmingCharacters(in: .whitespacesAndNewlines)
            return transcript.isEmpty ? nil : transcript
        } catch {
            return nil
        }
    }
}
