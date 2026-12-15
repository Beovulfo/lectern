import Foundation

/// Turns a recorded voice note into text on the device with Apple's speech recognition,
/// in whichever of the person's languages it was spoken.
enum NoteTranscriber {
    /// The transcript, or nil when no language could be recognised or nothing was said.
    static func transcribe(fileAt url: URL) async -> String? {
        guard let text = await SpeechLanguage.bestTranscript(of: url)?.text, !text.isEmpty else { return nil }
        return text
    }
}
