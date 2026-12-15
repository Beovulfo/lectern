import Foundation

/// The part of an episode to share as an audio clip, in seconds.
public struct ClipRange: Equatable, Sendable {
    public static let defaultLength: TimeInterval = 30
    public static let minimumLength: TimeInterval = 3
    public static let maximumLength: TimeInterval = 120

    public private(set) var start: TimeInterval
    public private(set) var end: TimeInterval
    /// Length of the episode the clip comes from.
    public let episodeLength: TimeInterval

    public var length: TimeInterval { end - start }

    /// The last `defaultLength` seconds before `position`, or the start of the episode
    /// when `position` is too early to fit them.
    public init(endingAt position: TimeInterval, episodeLength: TimeInterval) {
        self.episodeLength = max(episodeLength, 0)
        let wanted = min(Self.defaultLength, self.episodeLength)
        let end = min(max(position, wanted), self.episodeLength)
        self.start = max(end - wanted, 0)
        self.end = end
    }

    /// Moves the start, keeping the clip between the minimum and maximum length.
    public mutating func setStart(_ value: TimeInterval) {
        let lower = max(0, end - Self.maximumLength)
        let upper = max(lower, end - Self.minimumLength)
        start = min(max(value, lower), upper)
    }

    /// Moves the end, keeping the clip between the minimum and maximum length.
    public mutating func setEnd(_ value: TimeInterval) {
        let upper = min(episodeLength, start + Self.maximumLength)
        let lower = min(upper, start + Self.minimumLength)
        end = min(max(value, lower), upper)
    }

    /// "Episode title 12.30-13.00 Lectern.m4a": plain characters only, which every chat app accepts.
    public func fileName(episodeTitle: String) -> String {
        let unsafe = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let title = episodeTitle.components(separatedBy: unsafe).joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
        return "\(title.isEmpty ? "Clip" : title) \(Self.stamp(start))-\(Self.stamp(end)) Lectern.m4a"
    }

    /// "1.05.09" or "12.30": minutes and seconds, with hours when needed.
    static func stamp(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        let hours = total / 3600, minutes = (total % 3600) / 60, secs = total % 60
        return hours > 0
            ? String(format: "%d.%02d.%02d", hours, minutes, secs)
            : String(format: "%d.%02d", minutes, secs)
    }
}
