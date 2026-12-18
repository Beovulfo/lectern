import Foundation

/// When to stop playback, counted in listening time: a paused player does not use up the timer.
public enum SleepTimer: Hashable, Sendable {
    case minutes(Int)
    case endOfChapter

    public static let presets: [SleepTimer] = [.minutes(5), .minutes(15), .minutes(30), .minutes(45), .minutes(60), .endOfChapter]

    /// The volume is lowered over this many seconds before playback pauses.
    public static let fadeDuration: TimeInterval = 10

    public var label: String {
        switch self {
        case .minutes(let minutes): "\(minutes) min"
        case .endOfChapter: "End of episode"
        }
    }

    /// Volume for the time left: full until the fade starts, then down to 0.
    public static func volume(remaining: TimeInterval) -> Float {
        Float(min(max(remaining / fadeDuration, 0), 1))
    }
}
