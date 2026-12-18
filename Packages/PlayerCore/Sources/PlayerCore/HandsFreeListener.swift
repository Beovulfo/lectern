import Foundation

/// Decides when a hands-free recording ends, from what the mic hears every fraction of a second.
///
/// It used to end 2 s (Recall) or 2.6 s (Lectern mode) after the voice went quiet, which cut people
/// off while they were thinking, and a spoken "skip" was only read after the recording had ended
/// and been transcribed, so playback went on after a long silence instead of at once. Now it waits
/// 5 s of quiet once the person has spoken, gives them 10 s to start, counts recognised words as
/// speech even when the mic level is low (AirPods), and ends at once on a spoken "skip" or "next".
public struct HandsFreeListener: Sendable {
    public enum End: Equatable, Sendable {
        /// The person spoke and went quiet: keep the recording.
        case spoke
        /// Nothing was said: drop it and play on.
        case nothingSaid
        /// The person said only "skip" or "next": drop it and play on now.
        case skip
    }

    public struct Timing: Equatable, Sendable {
        /// Quiet after speaking that ends the recording.
        public var quiet: TimeInterval
        /// Time to start speaking before giving up.
        public var firstWords: TimeInterval
        /// The longest recording.
        public var longest: TimeInterval
        /// Quiet after a spoken "skip" before acting on it, so "next step is…" isn't taken for "next".
        public var afterSkip: TimeInterval

        public init(quiet: TimeInterval, firstWords: TimeInterval = 10, longest: TimeInterval,
                    afterSkip: TimeInterval = 0.8) {
            self.quiet = quiet
            self.firstWords = firstWords
            self.longest = longest
            self.afterSkip = afterSkip
        }

        /// A Recall answer.
        public static let answer = Timing(quiet: 5, longest: 120)
        /// A note in Lectern mode: room to say more.
        public static let note = Timing(quiet: 5, longest: 180)
    }

    /// Louder than this (dBFS, averaged) counts as voice.
    public static let voiceLevel: Float = -38
    /// Voice must add up to this long before it counts as speech, so a cough or a bump doesn't.
    public static let speechNeeded: TimeInterval = 0.4

    public let timing: Timing
    public private(set) var spoke = false
    private var lastSound: TimeInterval = 0
    private var voiceTime: TimeInterval = 0
    private var lastTime: TimeInterval = 0
    private var heardCount = 0

    public init(timing: Timing) {
        self.timing = timing
    }

    /// One look at the mic: `time` since the recording started, the level, and the words recognised
    /// so far (live, nil when live recognition isn't running). Returns how the recording ends, or nil.
    public mutating func hear(at time: TimeInterval, level: Float, words: String? = nil) -> End? {
        let step = max(0, time - lastTime)
        lastTime = time
        if level > Self.voiceLevel {
            voiceTime += step
            lastSound = time
            if voiceTime >= Self.speechNeeded { spoke = true }
        }
        // New words recognised: the person is talking, however quiet the mic.
        let count = words?.count ?? 0
        if count > heardCount {
            heardCount = count
            lastSound = time
            spoke = true
        }
        if spoke, Quiz.isSkip(words), time - lastSound >= timing.afterSkip { return .skip }
        if spoke, time - lastSound >= timing.quiet { return .spoke }
        if !spoke, time - lastSound >= timing.firstWords { return .nothingSaid }
        if time >= timing.longest { return spoke ? .spoke : .nothingSaid }
        return nil
    }
}
