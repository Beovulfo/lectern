import Foundation

/// Pure chapter-navigation rules: next, previous, auto-advance, and a focused run
/// ("Play what's left") that only visits some chapters.
public struct PlaylistNavigator: Equatable, Sendable {
    /// Pressing "previous" after this many seconds restarts the current chapter.
    public static let restartThreshold: TimeInterval = 3

    public enum PreviousAction: Equatable, Sendable {
        case restartCurrent
        case goTo(index: Int)
    }

    public let count: Int
    public private(set) var currentIndex: Int
    /// When set, next, previous and auto-advance only visit these chapters, in order.
    public private(set) var focus: [Int]?

    public init(count: Int, currentIndex: Int = 0) {
        precondition(count >= 0, "count must not be negative")
        self.count = count
        self.currentIndex = count == 0 ? 0 : min(max(currentIndex, 0), count - 1)
    }

    public var isEmpty: Bool { count == 0 }
    public var hasNext: Bool { nextIndex != nil }
    public var hasPrevious: Bool { previousIndex != nil }

    /// Chapters still to come in the focused run, the current one included; nil without a focus.
    public var focusRemaining: Int? {
        focus.map { indices in indices.count(where: { $0 >= currentIndex }) }
    }

    private var nextIndex: Int? {
        guard let focus else { return currentIndex + 1 < count ? currentIndex + 1 : nil }
        return focus.first { $0 > currentIndex }
    }

    private var previousIndex: Int? {
        guard let focus else { return currentIndex > 0 ? currentIndex - 1 : nil }
        return focus.last { $0 < currentIndex }
    }

    /// Moves to the next chapter. Returns the new index, or nil at the end of the playlist.
    @discardableResult
    public mutating func next() -> Int? {
        guard let nextIndex else { return nil }
        currentIndex = nextIndex
        return currentIndex
    }

    /// Called when a chapter plays to its end. Returns the chapter to play next, or nil to stop.
    /// A focused run ends with its last chapter.
    public mutating func chapterDidFinish() -> Int? {
        let next = next()
        if next == nil { focus = nil }
        return next
    }

    /// Previous chapter, or a restart of the current one if it has played long enough.
    public mutating func previous(elapsed: TimeInterval) -> PreviousAction {
        guard elapsed <= Self.restartThreshold, let previousIndex else { return .restartCurrent }
        currentIndex = previousIndex
        return .goTo(index: currentIndex)
    }

    /// Jumps to a chapter. Returns false if the index is out of range.
    /// Picking a chapter outside a focused run ends the run.
    @discardableResult
    public mutating func jump(to index: Int) -> Bool {
        guard (0..<count).contains(index) else { return false }
        currentIndex = index
        if let focus, !focus.contains(index) { self.focus = nil }
        return true
    }

    /// Starts a focused run over `indices` at its first chapter. Returns that chapter, or nil
    /// (and no focus) when none of the indices is in range.
    @discardableResult
    public mutating func startFocus(_ indices: [Int]) -> Int? {
        let valid = Array(Set(indices.filter { (0..<count).contains($0) })).sorted()
        guard let first = valid.first else {
            focus = nil
            return nil
        }
        focus = valid
        currentIndex = first
        return first
    }

    /// Back to playing every chapter, from where it is now.
    public mutating func endFocus() { focus = nil }
}
