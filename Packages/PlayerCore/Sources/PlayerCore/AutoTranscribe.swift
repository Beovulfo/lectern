import Foundation

/// When an episode is transcribed without being asked: short ones, while they play, and only
/// when there is no transcript file already, since a file costs nothing.
public enum AutoTranscribe {
    /// Longer episodes take more power to transcribe, so they wait for a tap.
    public static let maximumLength: TimeInterval = 20 * 60

    public struct Situation {
        public var enabled: Bool
        public var isPlaying: Bool
        public var duration: TimeInterval
        public var hasTranscript: Bool
        public var lowPower: Bool
        public var alreadyTried: Bool
        public var busy: Bool

        public init(enabled: Bool, isPlaying: Bool, duration: TimeInterval, hasTranscript: Bool,
                    lowPower: Bool, alreadyTried: Bool, busy: Bool) {
            self.enabled = enabled
            self.isPlaying = isPlaying
            self.duration = duration
            self.hasTranscript = hasTranscript
            self.lowPower = lowPower
            self.alreadyTried = alreadyTried
            self.busy = busy
        }
    }

    public static func shouldStart(_ situation: Situation) -> Bool {
        situation.enabled && situation.isPlaying && !situation.hasTranscript && !situation.lowPower
            && !situation.alreadyTried && !situation.busy
            && situation.duration > 0 && situation.duration < maximumLength
    }
}
