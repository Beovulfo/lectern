import Foundation

/// What Lectern remembers about a show it downloaded into a folder: its feed, to check for new
/// episodes later, and the newest episode it had then. Kept as a hidden file in that folder, so it
/// travels with the episodes and playlists never show it.
public struct PodcastShowInfo: Codable, Equatable, Sendable {
    public static let fileName = ".lectern-podcast.json"

    public var title: String
    public var feedURL: URL
    /// The publish date of the newest episode seen when episodes were last downloaded.
    public var newestSeen: Date?

    public init(title: String, feedURL: URL, newestSeen: Date?) {
        self.title = title
        self.feedURL = feedURL
        self.newestSeen = newestSeen
    }

    /// The info after downloading from `feed`: the newest date seen only moves forward.
    public func updated(with feed: PodcastFeed) -> PodcastShowInfo {
        var copy = self
        copy.title = feed.title
        if let url = feed.feedURL { copy.feedURL = url }
        if let newest = feed.episodes.compactMap(\.published).max(), newest > (newestSeen ?? .distantPast) {
            copy.newestSeen = newest
        }
        return copy
    }

    /// Episodes out since the last download, for "Check for new episodes".
    public func newEpisodes(in feed: PodcastFeed) -> [PodcastEpisode] {
        guard let newestSeen else { return [] }
        return feed.episodes.filter { ($0.published ?? .distantPast) > newestSeen }
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    public static func decode(_ data: Data) -> PodcastShowInfo? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(PodcastShowInfo.self, from: data)
    }
}

/// File sizes as people read them: "48 MB", "1.2 GB".
public enum ByteSize {
    public static func text(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
