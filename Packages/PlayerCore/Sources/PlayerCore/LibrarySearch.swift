import Foundation

/// Matches a search across playlist names, episode titles and chapter titles, ignoring case and accents.
public enum LibrarySearch {
    public struct Episode: Hashable, Sendable {
        public let playlist: String
        public let chapterID: String
        public let title: String
        /// The episode's chapters (its topics): title and start in seconds.
        public let chapters: [Mark]

        public init(playlist: String, chapterID: String, title: String, chapters: [Mark] = []) {
            self.playlist = playlist
            self.chapterID = chapterID
            self.title = title
            self.chapters = chapters
        }
    }

    public struct Mark: Hashable, Sendable {
        public let title: String
        public let start: Double

        public init(title: String, start: Double) {
            self.title = title
            self.start = start
        }
    }

    /// A chapter whose title matches, with its episode.
    public struct ChapterHit: Hashable, Sendable {
        public let episode: Episode
        public let chapter: Mark
    }

    /// Chapters whose title matches, in library order.
    public static func chapters(matching query: String, in episodes: [Episode]) -> [ChapterHit] {
        episodes.flatMap { episode in
            episode.chapters.filter { matches(query, $0.title) }.map { ChapterHit(episode: episode, chapter: $0) }
        }
    }

    /// True when every word of the query appears in the text, in any order.
    public static func matches(_ query: String, _ text: String) -> Bool {
        let words = query.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return false }
        return words.allSatisfy { text.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    /// Episodes whose title matches, titles that start with the query first.
    public static func episodes(matching query: String, in episodes: [Episode]) -> [Episode] {
        let found = episodes.filter { matches(query, $0.title) }
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        return found.enumerated().sorted { lhs, rhs in
            let lhsPrefix = lhs.element.title.range(of: trimmed, options: [.caseInsensitive, .diacriticInsensitive,
                                                                           .anchored]) != nil
            let rhsPrefix = rhs.element.title.range(of: trimmed, options: [.caseInsensitive, .diacriticInsensitive,
                                                                           .anchored]) != nil
            return lhsPrefix != rhsPrefix ? lhsPrefix : lhs.offset < rhs.offset
        }.map(\.element)
    }
}
