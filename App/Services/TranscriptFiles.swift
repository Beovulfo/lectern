import CryptoKit
import Foundation
import PlayerCore

/// Where an episode's transcript lives: "Episode.vtt" or ".srt" next to the audio, or, when the
/// folder couldn't be written, a copy in Lectern's own storage. Both are checked before any
/// transcribing, so an episode is only ever transcribed once.
enum TranscriptFiles {
    /// The episode's timed transcript, from whichever place has one.
    static func cues(for audio: URL) -> [TranscriptCue] {
        for url in ClipTranscript.sidecarURLs(forEpisodeAt: audio) + [cacheURL(for: audio)] {
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let cues = TranscriptParser.parse(text)
            if !cues.isEmpty { return cues }
        }
        return []
    }

    /// A plain "Episode.txt" counts as a transcript too: it's shown nowhere yet, but it means
    /// the person has one, so nothing is transcribed.
    static func hasPlainText(for audio: URL) -> Bool {
        FileManager.default.fileExists(atPath: audio.deletingPathExtension().appendingPathExtension("txt").path)
    }

    /// Saves next to the audio when the folder allows it, otherwise in Lectern's own storage.
    /// Never replaces a transcript that is already there, unless `replacing` (Transcribe again).
    static func save(_ vtt: String, for audio: URL, replacing: Bool = false) throws {
        guard let target = ClipTranscript.sidecarURLs(forEpisodeAt: audio).first,
              replacing || !FileManager.default.fileExists(atPath: target.path) else { return }
        do {
            try coordinatedWrite(vtt, to: target)
        } catch {
            let cache = cacheURL(for: audio)
            try FileManager.default.createDirectory(at: cache.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try vtt.write(to: cache, atomically: true, encoding: .utf8)
        }
    }

    /// Application Support/Transcripts/<hash of the episode's path>.vtt
    static func cacheURL(for audio: URL) -> URL {
        let digest = SHA256.hash(data: Data(audio.standardizedFileURL.path.utf8))
        let name = digest.map { String(format: "%02x", $0) }.joined()
        return URL.applicationSupportDirectory.appending(path: "Transcripts/\(name).vtt")
    }

    private static func coordinatedWrite(_ text: String, to target: URL) throws {
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forReplacing, error: &coordinationError) { url in
            do {
                try text.write(to: url, atomically: true, encoding: .utf8)
            } catch {
                writeError = error
            }
        }
        if let error = coordinationError ?? writeError { throw error }
    }
}
