import Foundation

/// How far along a chapter is, for the check marks and rings in the chapter list.
public enum ChapterStatus: Equatable, Sendable {
    case unplayed
    /// Started but not listened: the fraction played, between 0 and 1.
    case partial(Double)
    case listened
}

/// The rules for listened chapters, resume points and "Play what's left".
public enum ChapterProgress {
    /// A chapter counts as listened once it has played to this share of its length.
    public static let listenedShare = 0.95
    /// Stops this close to the start keep no resume point: the chapter starts over.
    public static let minimumResume: TimeInterval = 5

    /// Whether a position counts as listening to the chapter.
    public static func isListened(position: TimeInterval, duration: TimeInterval) -> Bool {
        duration > 0 && position >= duration * listenedShare
    }

    /// The status shown for a chapter.
    /// - Parameter fraction: the share played when it was last left, if it has a resume point.
    public static func status(isListened: Bool, fraction: Double?) -> ChapterStatus {
        if isListened { return .listened }
        guard let fraction, fraction > 0 else { return .unplayed }
        return .partial(min(fraction, 1))
    }

    /// Where to resume a chapter left at `position`: nil means start from the beginning.
    public static func resumePoint(position: TimeInterval, duration: TimeInterval) -> TimeInterval? {
        guard position >= minimumResume, !isListened(position: position, duration: duration) else { return nil }
        return position
    }

    /// How many of `chapterIDs` are listened. IDs of hidden or deleted files don't count.
    public static func listenedCount(of chapterIDs: [String], listened: Set<String>) -> Int {
        chapterIDs.reduce(0) { $0 + (listened.contains($1) ? 1 : 0) }
    }

    /// The chapter indices that "Play what's left" plays, in order: not yet listened, or, for
    /// review, flagged.
    public static func queue(chapterIDs: [String], listened: Set<String>, flagged: Set<String>,
                             focus: PlayFocus) -> [Int] {
        chapterIDs.indices.filter { index in
            switch focus {
            case .unlistened: !listened.contains(chapterIDs[index])
            case .flagged: flagged.contains(chapterIDs[index])
            }
        }
    }
}

/// Which chapters a focused run plays.
public enum PlayFocus: String, Equatable, Sendable {
    /// Every chapter not yet listened.
    case unlistened
    /// Every chapter flagged for review.
    case flagged
}
