import Foundation

/// Matches a search across playlist names and episode titles, ignoring case and accents.
public enum LibrarySearch {
    public struct Episode: Hashable, Sendable {
        public let playlist: String
        public let chapterID: String
        public let title: String

        public init(playlist: String, chapterID: String, title: String) {
            self.playlist = playlist
            self.chapterID = chapterID
            self.title = title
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
