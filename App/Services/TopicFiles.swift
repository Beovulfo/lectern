import CryptoKit
import Foundation
import PlayerCore

/// Where an episode's topics live: "Episode.chapters.vtt" next to the audio, or, when the folder
/// couldn't be written, a copy in Lectern's own storage. Topics embedded in the audio file are
/// used only when neither exists, so a file the person made always wins.
enum TopicFiles {
    /// The episode's topics from a file, or none. Lectern's copy goes first: it only exists when
    /// newer topics could not be written into the folder.
    static func topics(for audio: URL) -> [EpisodeMarker] {
        for url in [cacheURL(for: audio), TopicFile.sidecarURL(forEpisodeAt: audio)] {
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let topics = TopicFile.parse(text)
            if !topics.isEmpty { return topics }
        }
        return []
    }

    /// Saves topics next to the audio when the folder allows it, otherwise in Lectern's storage.
    /// Replaces topics saved before: the person asked for new ones.
    /// Also the place automatic topics (made on the iPhone) will be saved, later.
    static func save(_ topics: [EpisodeMarker], for audio: URL, duration: TimeInterval?) throws {
        let vtt = TopicFile.webVTT(topics, duration: duration)
        let target = TopicFile.sidecarURL(forEpisodeAt: audio)
        do {
            try coordinatedWrite(vtt, to: target)
            try? FileManager.default.removeItem(at: cacheURL(for: audio))
        } catch {
            let cache = cacheURL(for: audio)
            try FileManager.default.createDirectory(at: cache.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try vtt.write(to: cache, atomically: true, encoding: .utf8)
        }
    }

    /// Application Support/Topics/<hash of the episode's path>.vtt
    static func cacheURL(for audio: URL) -> URL {
        let digest = SHA256.hash(data: Data(audio.standardizedFileURL.path.utf8))
        let name = digest.map { String(format: "%02x", $0) }.joined()
        return URL.applicationSupportDirectory.appending(path: "Topics/\(name).vtt")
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
