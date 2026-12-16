import Foundation

/// After each topic, playback stops so the person can speak: an answer to "What did you just learn?"
/// (Quiz me, graded by their AI at the end) or a free note on the topic (Notes, no grading). Either
/// can open the mic by itself (hands-free), for listening with AirPods.
public enum QuizMode: String, CaseIterable, Sendable {
    case off
    /// Quiz me, waiting for a tap on the mic.
    case afterTopic
    /// Quiz me, opening the mic by itself.
    case handsFree
    /// Notes after each topic, waiting for a tap on the mic.
    case notes
    /// Notes after each topic, opening the mic by itself.
    case notesHandsFree

    /// What happens after each topic, leaving the mic aside.
    public enum Kind: String, CaseIterable, Sendable {
        case off, quiz, notes

        public var label: String {
            switch self {
            case .off: "Off"
            case .quiz: "Quiz me"
            case .notes: "Notes after each topic"
            }
        }
    }

    public init(kind: Kind, handsFree: Bool) {
        switch kind {
        case .off: self = .off
        case .quiz: self = handsFree ? .handsFree : .afterTopic
        case .notes: self = handsFree ? .notesHandsFree : .notes
        }
    }

    public var kind: Kind {
        switch self {
        case .off: .off
        case .afterTopic, .handsFree: .quiz
        case .notes, .notesHandsFree: .notes
        }
    }

    /// Whether the mic opens by itself after the chime.
    public var opensMic: Bool { self == .handsFree || self == .notesHandsFree }

    public var label: String {
        kind == .off ? kind.label : kind.label + (opensMic ? ", hands-free" : "")
    }

    public static let storageKey = "quizMode"
}

/// Quiz me while listening: the question waiting for an answer, and the answers given so far.
public struct QuizSession: Equatable, Sendable {
    public struct Prompt: Equatable, Sendable, Identifiable {
        public let chapterID: String
        public let topicIndex: Int
        public let title: String
        /// The last topic of the episode: after its answer, the results.
        public let isLast: Bool
        public var id: String { "\(chapterID)#\(topicIndex)" }

        public init(chapterID: String, topicIndex: Int, title: String, isLast: Bool) {
            self.chapterID = chapterID
            self.topicIndex = topicIndex
            self.title = title
            self.isLast = isLast
        }
    }

    public struct Answer: Equatable, Sendable {
        public let chapterID: String
        public let topicIndex: Int
        /// The voice note holding the answer; its text comes from the notes.
        public let noteID: String

        public init(chapterID: String, topicIndex: Int, noteID: String) {
            self.chapterID = chapterID
            self.topicIndex = topicIndex
            self.noteID = noteID
        }
    }

    public var mode: QuizMode
    public var prompt: Prompt?
    public var answers: [Answer] = []
    /// Shows "Check my answers with AI" after the last topic's answer, until playback goes on.
    public var showsResults = false

    public init(mode: QuizMode = .off) {
        self.mode = mode
    }

    /// Keeps an answer to the prompt, and moves on: to the results after the last topic.
    public mutating func answer(noteID: String) {
        guard let prompt else { return }
        answers.removeAll { $0.chapterID == prompt.chapterID && $0.topicIndex == prompt.topicIndex }
        answers.append(Answer(chapterID: prompt.chapterID, topicIndex: prompt.topicIndex, noteID: noteID))
        showsResults = prompt.isLast
        self.prompt = nil
    }
}

public enum Quiz {
    /// The question asked after each topic.
    public static let question = "What did you just learn?"

    /// The topic whose end playback just reached, playing on from `before` to `after`; the last topic
    /// ends a second before the episode does, so the pause comes before the next episode starts.
    /// A jump (a seek, or more than 3 s at once) reaches no end.
    public static func topicEnded(from before: TimeInterval, to after: TimeInterval,
                                  in topics: [EpisodeMarker], duration: TimeInterval) -> Int? {
        guard topics.count > 1, after > before, after - before <= 3 else { return nil }
        return topics.indices.last { index in
            let end = index + 1 < topics.count ? topics[index + 1].start : duration - 1
            return end > topics[index].start && before < end && after >= end
        }
    }

    /// Whether a short spoken answer is really "skip" or "next" (English or Spanish): that answer is
    /// dropped and the topic counts as skipped.
    public static func isSkip(_ text: String?) -> Bool {
        let words = (text ?? "").lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        let skipWords: Set = ["skip", "next", "pass", "siguiente", "saltar", "salta", "paso", "pasa"]
        return (1...3).contains(words.count) && words.contains(where: skipWords.contains)
    }

    /// One episode's part of the report: its topics, transcript and the answers, by topic.
    public struct Episode: Equatable, Sendable {
        public let title: String
        public let topics: [EpisodeMarker]
        public let cues: [TranscriptCue]
        public let duration: TimeInterval
        /// The answer's text by topic index; nil while it is still being transcribed.
        public let answers: [Int: String?]

        public init(title: String, topics: [EpisodeMarker], cues: [TranscriptCue], duration: TimeInterval,
                    answers: [Int: String?]) {
            self.title = title
            self.topics = topics
            self.cues = cues
            self.duration = duration
            self.answers = answers
        }
    }

    /// Quiz me: who is speaking, what the material is, and how to grade each answer.
    public static let prompt = """
    Context: I am a learner studying with Lectern, an audio player. I listened to the podcast episode(s) \
    below. After each topic, the player paused and asked me "\(question)", and I answered out loud. \
    Below, for each topic I answered: the topic's title and time, the transcript of that part of the \
    episode (what I heard), the question, and my answer. My answers were transcribed by speech \
    recognition, so ignore small word errors. Topics I skipped are not included.

    You are my tutor. Grade my answers one by one, each only against the transcript of its own topic:
    1. A score from 0 to 5.
    2. What I got right.
    3. What I missed or got wrong, quoting the transcript.
    4. One follow-up question to check I really understood.

    Finish with a short summary: my average score and the topics I should listen to again.
    """

    /// Notes after each topic: who is speaking, what the material is, and that the notes may hold requests.
    public static let notesPrompt = """
    Context: I am a learner studying with Lectern, an audio player. I listened to the podcast episode(s) \
    below. After each topic, the player paused and I recorded a short spoken note about it. Below, for \
    each topic I noted: the topic's title and time, the transcript of that part of the episode (what I \
    heard), and my note. My notes were transcribed by speech recognition, so ignore small word errors. \
    Topics without a note are not included.

    You are my study partner. My notes may be thoughts, questions or requests to you, for example \
    "quiz me on this", "let's rehearse this", "I don't understand this, give me more examples", or \
    "remind me to review this tomorrow". Go topic by topic:
    1. If the note asks for something, do it, using the transcript of that topic as the source.
    2. If the note is a question or shows a misunderstanding, answer or correct it from the transcript.
    3. If the note is just a thought, reply briefly, adding one thing from the transcript worth remembering.

    If I asked to be reminded or to review something later and you can't set reminders, end with a short \
    "To review" list (topic, when) that I can copy into my reminders.
    """

    /// The text for the AI: the prompt, then for each episode and topic spoken about, the topic's
    /// transcript and what was said (with the question, for Quiz me). Skipped topics and empty answers
    /// (silence, or not transcribed) are left out: not every topic is worth a question.
    public static func report(_ episodes: [Episode], kind: QuizMode.Kind = .quiz, playlist: String? = nil) -> String {
        var parts = [kind == .notes ? notesPrompt : prompt]
        if let playlist, !playlist.isEmpty { parts.append("Playlist: \(playlist)") }
        for episode in episodes {
            let answered = episode.answers.keys.sorted().filter { index in
                episode.topics.indices.contains(index) && !(answerText(episode, index) ?? "").isEmpty
            }
            guard !answered.isEmpty else { continue }
            parts.append("# Episode: \(episode.title)")
            for index in answered {
                let start = episode.topics[index].start
                let end = index + 1 < episode.topics.count ? episode.topics[index + 1].start : episode.duration
                let text = episode.cues.filter { $0.start < end && $0.end > start }.map(\.text).joined(separator: " ")
                let said = answerText(episode, index) ?? ""
                let spoken = kind == .notes ? "My note: \(said)" : "Question: \(question)\n\nMy answer: \(said)"
                parts.append("""
                ## Topic \(index + 1): \(episode.topics[index].title) \
                [\(TopicPrompt.clock(start))–\(TopicPrompt.clock(end))]

                Transcript:
                \(text.isEmpty ? "(no transcript for this part)" : text)

                \(spoken)
                """)
            }
        }
        return parts.joined(separator: "\n\n") + "\n"
    }

    private static func answerText(_ episode: Episode, _ index: Int) -> String? {
        (episode.answers[index] ?? nil)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// How many answers the report would hold.
    public static func answerCount(_ episodes: [Episode]) -> Int {
        episodes.reduce(0) { total, episode in
            total + episode.answers.keys.filter { !(answerText(episode, $0) ?? "").isEmpty }.count
        }
    }

    /// A soft two-note chime as a WAV file (16-bit mono), made in code so the app carries no sound file.
    public static func chimeWAV(sampleRate: Int = 22_050) -> Data {
        let notes: [(frequency: Double, start: Double)] = [(880, 0), (1318.5, 0.12)]
        let length = 0.55
        let count = Int(length * Double(sampleRate))
        var samples = [Int16](repeating: 0, count: count)
        for index in 0..<count {
            let time = Double(index) / Double(sampleRate)
            var value = 0.0
            for note in notes where time >= note.start {
                let age = time - note.start
                value += sin(2 * .pi * note.frequency * age) * exp(-age * 7) * min(age / 0.01, 1)
            }
            samples[index] = Int16(max(min(value * 0.3, 1), -1) * Double(Int16.max))
        }
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let bytes = count * 2
        data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36 + bytes))
        data.append(contentsOf: Array("WAVEfmt ".utf8)); append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(UInt32(sampleRate)); append(UInt32(sampleRate * 2)); append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); append(UInt32(bytes))
        samples.forEach { append($0) }
        return data
    }
}
