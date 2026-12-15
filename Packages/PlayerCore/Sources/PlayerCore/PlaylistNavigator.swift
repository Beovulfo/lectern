import Foundation

/// Pure chapter-navigation rules: next, previous, auto-advance.
public struct PlaylistNavigator: Equatable, Sendable {
    /// Pressing "previous" after this many seconds restarts the current chapter.
    public static let restartThreshold: TimeInterval = 3

    public enum PreviousAction: Equatable, Sendable {
        case restartCurrent
        case goTo(index: Int)
    }

    public let count: Int
    public private(set) var currentIndex: Int

    public init(count: Int, currentIndex: Int = 0) {
        precondition(count >= 0, "count must not be negative")
        self.count = count
        self.currentIndex = count == 0 ? 0 : min(max(currentIndex, 0), count - 1)
    }

    public var isEmpty: Bool { count == 0 }
    public var hasNext: Bool { currentIndex + 1 < count }
    public var hasPrevious: Bool { currentIndex > 0 }

    /// Moves to the next chapter. Returns the new index, or nil at the end of the playlist.
    @discardableResult
    public mutating func next() -> Int? {
        guard hasNext else { return nil }
        currentIndex += 1
        return currentIndex
    }

    /// Called when a chapter plays to its end. Returns the chapter to play next, or nil to stop.
    public mutating func chapterDidFinish() -> Int? { next() }

    /// Previous chapter, or a restart of the current one if it has played long enough.
    public mutating func previous(elapsed: TimeInterval) -> PreviousAction {
        if elapsed > Self.restartThreshold || !hasPrevious {
            return .restartCurrent
        }
        currentIndex -= 1
        return .goTo(index: currentIndex)
    }

    /// Jumps to a chapter. Returns false if the index is out of range.
    @discardableResult
    public mutating func jump(to index: Int) -> Bool {
        guard (0..<count).contains(index) else { return false }
        currentIndex = index
        return true
    }
}
