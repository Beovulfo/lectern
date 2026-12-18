import Foundation

/// The two skip buttons: 10 seconds back or ahead. Tap again to go further.
public enum SkipInterval: CaseIterable, Sendable {
    case back10, forward10

    public var seconds: TimeInterval {
        switch self {
        case .back10: -10
        case .forward10: 10
        }
    }

    /// Spoken by VoiceOver.
    public var label: String {
        switch self {
        case .back10: "Back 10 seconds"
        case .forward10: "Forward 10 seconds"
        }
    }

    public var systemImage: String {
        switch self {
        case .back10: "gobackward.10"
        case .forward10: "goforward.10"
        }
    }

    /// The new position, kept inside 0...duration.
    public func target(from current: TimeInterval, duration: TimeInterval) -> TimeInterval {
        let upper = duration.isFinite && duration > 0 ? duration : .greatestFiniteMagnitude
        return min(max(current + seconds, 0), upper)
    }
}
