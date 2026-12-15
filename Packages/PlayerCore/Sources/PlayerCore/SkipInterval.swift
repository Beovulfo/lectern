import Foundation

/// The four skip buttons.
public enum SkipInterval: CaseIterable, Sendable {
    case back30, back15, forward15, forward30

    public var seconds: TimeInterval {
        switch self {
        case .back30: -30
        case .back15: -15
        case .forward15: 15
        case .forward30: 30
        }
    }

    /// Spoken by VoiceOver.
    public var label: String {
        switch self {
        case .back30: "Back 30 seconds"
        case .back15: "Back 15 seconds"
        case .forward15: "Forward 15 seconds"
        case .forward30: "Forward 30 seconds"
        }
    }

    public var systemImage: String {
        switch self {
        case .back30: "gobackward.30"
        case .back15: "gobackward.15"
        case .forward15: "goforward.15"
        case .forward30: "goforward.30"
        }
    }

    /// The new position, kept inside 0...duration.
    public func target(from current: TimeInterval, duration: TimeInterval) -> TimeInterval {
        let upper = duration.isFinite && duration > 0 ? duration : .greatestFiniteMagnitude
        return min(max(current + seconds, 0), upper)
    }
}
