import Foundation

/// Decides when a hands-free recording ends, from what the mic hears every fraction of a second.
///
/// It used to end 2 s (Recall) or 2.6 s (Lectern mode) after the voice went quiet, which cut people
/// off while they were thinking, and a spoken "skip" was only read after the recording had ended
/// and been transcribed, so playback went on after a long silence instead of at once. Now it waits
/// 5 s of quiet once the person has spoken, gives them 10 s to start, counts recognised words as
/// speech even when the mic level is low (AirPods), and ends at once on a spoken "skip" or "next".
///
/// Now (Toni): 3 s without talking saves what was said; nothing said in the first 5 s skips.
///
/// The 5 s wait then never ended in a real room: voice was anything louder than a fixed −38 dBFS,
/// and background noise (traffic, a fan, the AirPods' call-mode mic) sits above that, so the quiet
/// never began. Voice is now measured against the room's own noise floor, and saying "save" or
/// "done" at the end saves the note at once.
public struct HandsFreeListener: Sendable {
    public enum End: Equatable, Sendable {
        /// The person spoke and went quiet: keep the recording.
        case spoke
        /// Nothing was said: drop it and play on.
        case nothingSaid
        /// The person said only "skip" or "next": drop it and play on now.
        case skip
        /// The person ended with "save" or "done": keep it now (the word is taken off the note).
        case save
        /// The person ended with "try again": throw this take away and record again.
        case retry
    }

    public struct Timing: Equatable, Sendable {
        /// Quiet after speaking that ends the recording.
        public var quiet: TimeInterval
        /// Time to start speaking before giving up.
        public var firstWords: TimeInterval
        /// The longest recording.
        public var longest: TimeInterval
        /// How long the words must stay unchanged after a spoken "skip" or "save" before acting on it,
        /// so "next step is…" isn't taken for "next". Timed from the words, not the mic level, which
        /// background noise kept high: that made "skip" slow.
        public var afterSkip: TimeInterval

        public init(quiet: TimeInterval, firstWords: TimeInterval = 10, longest: TimeInterval,
                    afterSkip: TimeInterval = 0.8) {
            self.quiet = quiet
            self.firstWords = firstWords
            self.longest = longest
            self.afterSkip = afterSkip
        }

        /// A Recall answer.
        /// Toni's rule (2026-12-18): 5 s to start talking after the chime, else skipped; once talking,
        /// 3 s without talking saves.
        public static let answer = Timing(quiet: 3, firstWords: 5, longest: 120)
        /// A note in Lectern mode: room to say more.
        public static let note = Timing(quiet: 3, firstWords: 5, longest: 180)
    }

    /// Voice must be this much louder than the room's noise floor (dB)…
    public static let voiceAboveFloor: Float = 12
    /// …and at least this loud (dBFS, averaged), so a silent room's hiss doesn't count.
    public static let quietestVoice: Float = -50
    /// How fast the noise floor follows a louder room, in dB per second (it follows a quieter one at once),
    /// so speech, which dips between words, doesn't become the floor, but a fan switched on does.
    public static let floorRise: Float = 1
    /// Where the floor starts at most, so someone talking as the mic opens isn't taken for the room.
    public static let startingFloor: Float = -40
    /// Voice must add up to this long before it counts as speech, so a cough or a bump doesn't.
    public static let speechNeeded: TimeInterval = 0.4

    public let timing: Timing
    public private(set) var spoke = false
    private var lastSound: TimeInterval = 0
    private var voiceTime: TimeInterval = 0
    private var lastTime: TimeInterval = 0
    private var heardCount = 0
    private var lastWords: String?
    private var wordsChanged: TimeInterval = 0
    private var floor: Float?

    public init(timing: Timing) {
        self.timing = timing
    }

    /// One look at the mic, with one live transcript (nil when live recognition isn't running).
    public mutating func hear(at time: TimeInterval, level: Float, words: String? = nil) -> End? {
        hear(at: time, level: level, transcripts: words.map { [$0] } ?? [])
    }

    /// One look at the mic: `time` since the recording started, the level, and what each language's
    /// live recogniser has heard so far. A command counts if any of them heard it: an English "skip"
    /// can come out of the Spanish recogniser as "esquí", so the longest transcript alone can miss it.
    /// Returns how the recording ends, or nil.
    public mutating func hear(at time: TimeInterval, level: Float, transcripts: [String]) -> End? {
        let words = transcripts.max { $0.count < $1.count }
        let changeKey = transcripts.joined(separator: "\u{1F}")
        let step = max(0, time - lastTime)
        lastTime = time
        let floor = noiseFloor(after: level, step: step)
        if level > max(floor + Self.voiceAboveFloor, Self.quietestVoice) {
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
        if changeKey != lastWords {
            if count > 0 { lastSound = time }
            lastWords = changeKey
            wordsChanged = time
        }
        if time - wordsChanged >= timing.afterSkip, let command = Self.command(in: transcripts) { return command }
        if spoke, time - lastSound >= timing.quiet { return .spoke }
        if !spoke, time - lastSound >= timing.firstWords { return .nothingSaid }
        if time >= timing.longest { return spoke ? .spoke : .nothingSaid }
        return nil
    }

    /// A spoken command heard by any recogniser: skip first (it throws the take away), then try again, then save.
    static func command(in transcripts: [String]) -> End? {
        if transcripts.contains(where: { Quiz.endsWithSkip($0) }) { return .skip }
        if transcripts.contains(where: { Quiz.endsWithRetry($0) }) { return .retry }
        if transcripts.contains(where: { Quiz.endsWithSave($0) }) { return .save }
        return nil
    }

    /// The room's level without the voice: drops to any quieter moment, rises only slowly.
    private mutating func noiseFloor(after level: Float, step: TimeInterval) -> Float {
        let next = floor.map { min(level, $0 + Self.floorRise * Float(step)) } ?? min(level, Self.startingFloor)
        floor = next
        return next
    }
}
