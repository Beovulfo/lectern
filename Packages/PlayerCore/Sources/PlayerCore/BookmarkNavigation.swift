import Foundation

/// A bookmarked spot in a playlist: which chapter and where in it.
public struct BookmarkSpot: Comparable, Sendable {
    public let chapterIndex: Int
    public let position: TimeInterval

    public init(chapterIndex: Int, position: TimeInterval) {
        self.chapterIndex = chapterIndex
        self.position = position
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.chapterIndex, lhs.position) < (rhs.chapterIndex, rhs.position)
    }
}

/// Previous and next bookmark across the whole playlist, in listening order.
public enum BookmarkNavigation {
    /// "Previous" skips a bookmark you are within this many seconds after, like a track's restart.
    public static let tolerance: TimeInterval = 3

    public static func next(after current: BookmarkSpot, in spots: [BookmarkSpot]) -> BookmarkSpot? {
        let ahead = BookmarkSpot(chapterIndex: current.chapterIndex, position: current.position + 0.5)
        return spots.filter { $0 > ahead }.min()
    }

    public static func previous(before current: BookmarkSpot, in spots: [BookmarkSpot]) -> BookmarkSpot? {
        let behind = BookmarkSpot(chapterIndex: current.chapterIndex, position: current.position - tolerance)
        return spots.filter { $0 < behind }.max()
    }
}
