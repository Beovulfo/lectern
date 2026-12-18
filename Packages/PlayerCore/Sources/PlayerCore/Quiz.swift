import Foundation

/// After each topic, playback stops so the person can speak: an answer to "What did you just learn?"
/// (Recall, graded by their AI at the end) or a free note on the topic (Notes, no grading). Either
/// can open the mic by itself (hands-free), for listening with AirPods.
public enum QuizMode: String, CaseIterable, Sendable {
    case off
    /// Recall, waiting for a tap on the mic.
    case afterTopic
    /// Recall, opening the mic by itself.
    case handsFree
    /// Lectern mode (a free note after each topic), waiting for a tap on the mic.
    case notes
    /// Lectern mode, opening the mic by itself.
    case notesHandsFree

    /// What happens after each topic, leaving the mic aside.
    public enum Kind: String, CaseIterable, Sendable, Codable {
        case off, quiz, notes

        public var label: String {
            switch self {
            case .off: "Off"
            case .quiz: "Recall"
            case .notes: "Lectern mode"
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

/// Automatic pauses belong to a playback pass, not to an open recording sheet.
public struct QuizPauseProgress: Equatable, Sendable {
    private enum Boundary: Hashable, Sendable {
        case topicEnd(TimeInterval)
        case episodeEnd
    }

    private var asked: Set<Boundary> = []
    private var resumeFloor: TimeInterval?

    public init() {}

    /// Mark before opening the mic: saving, skipping, retrying and stale time ticks cannot reopen it.
    public mutating func claim(_ index: Int, in topics: [EpisodeMarker], at position: TimeInterval) -> Bool {
        guard topics.indices.contains(index) else { return false }
        let boundary: Boundary = index + 1 < topics.count ? .topicEnd(topics[index + 1].start) : .episodeEnd
        guard asked.insert(boundary).inserted else { return false }
        resumeFloor = position
        return true
    }

    public var hasAskedEpisodeEnd: Bool { asked.contains(.episodeEnd) }

    /// A delayed time update must not move playback behind the automatic pause.
    public mutating func takeResumeFloor() -> TimeInterval? {
        defer { resumeFloor = nil }
        return resumeFloor
    }

    /// A deliberate seek takes precedence over an earlier automatic pause.
    public mutating func clearResumeFloor() { resumeFloor = nil }

    /// Only a deliberate backward seek re-arms boundaries ahead of the chosen position.
    public mutating func rewind(to position: TimeInterval, duration: TimeInterval) {
        asked = asked.filter {
            switch $0 {
            case .topicEnd(let end): end <= position
            case .episodeEnd: duration - 1 <= position
            }
        }
    }
}

/// Recall while listening: the question waiting for an answer, and the answers given so far.
public struct QuizSession: Equatable, Sendable {
    public struct Prompt: Equatable, Sendable, Identifiable {
        public let chapterID: String
        public let topicIndex: Int
        public let title: String
        /// The last topic of the episode: after its answer, the results.
        public let isLast: Bool
        /// Identifies this occurrence, including an intentional replay of the same topic.
        public let id = UUID()

        public init(chapterID: String, topicIndex: Int, title: String, isLast: Bool) {
            self.chapterID = chapterID
            self.topicIndex = topicIndex
            self.title = title
            self.isLast = isLast
        }
    }

    public struct Answer: Equatable, Sendable, Codable {
        public let chapterID: String
        public let topicIndex: Int
        /// The voice note holding the answer; its text comes from the notes.
        public let noteID: String
        /// An answer to the question (Recall) or a free note (Lectern mode).
        public let kind: QuizMode.Kind
        /// When it was said, so answers kept between launches can expire.
        public let date: Date

        public init(chapterID: String, topicIndex: Int, noteID: String, kind: QuizMode.Kind = .quiz,
                    date: Date = .now) {
            self.chapterID = chapterID
            self.topicIndex = topicIndex
            self.noteID = noteID
            self.kind = kind
            self.date = date
        }
    }

    public var mode: QuizMode
    public var prompt: Prompt?
    public var answers: [Answer] = []
    /// Shows "Evaluate My Answers with AI" after the last topic's answer, until playback goes on.
    public var showsResults = false
    /// Boundaries already offered during this playback pass.
    public var pauseProgress = QuizPauseProgress()
    /// The episode reached its end during (or instead of) its last pause: the next one waits for it.
    public var waitsAtEnd = false

    public init(mode: QuizMode = .off, answers: [Answer] = []) {
        self.mode = mode
        self.answers = answers
    }

    /// The answers saved between launches. They never expire, so a missed moment to send them can
    /// come later; answering a topic again replaces its answer, and a deleted note drops out.
    public static func savedAnswers(from data: Data?) -> [Answer] {
        guard let data, let answers = try? JSONDecoder().decode([Answer].self, from: data) else { return [] }
        return answers
    }

    public static let answersStorageKey = "quizAnswers"

    /// The answers as saved between launches.
    public static func data(for answers: [Answer]) -> Data? { try? JSONEncoder().encode(answers) }

    /// Keeps an answer to the prompt, and moves on: to the results after the last topic.
    public mutating func answer(noteID: String) {
        guard let prompt else { return }
        answers.removeAll { $0.chapterID == prompt.chapterID && $0.topicIndex == prompt.topicIndex }
        answers.append(Answer(chapterID: prompt.chapterID, topicIndex: prompt.topicIndex, noteID: noteID,
                              kind: mode.kind == .notes ? .notes : .quiz))
        showsResults = prompt.isLast
        self.prompt = nil
    }
}

public enum Quiz {
    /// The question asked after each topic.
    public static let question = "What did you just learn?"
    /// What Lectern mode asks after each topic.
    public static let notesQuestion = "Anything to note, ask or review later?"

    /// The topic whose end playback just reached, playing on from `before` to `after`; the last topic
    /// ends a second before the episode does, so the pause comes before the next episode starts.
    /// A jump (a seek, or more than 3 s at once) reaches no end.
    public static func topicEnded(from before: TimeInterval, to after: TimeInterval,
                                  in topics: [EpisodeMarker], duration: TimeInterval) -> Int? {
        guard !topics.isEmpty, after > before, after - before <= 3 else { return nil }
        return topics.indices.last { index in
            let end = index + 1 < topics.count ? topics[index + 1].start : duration - 1
            return end > topics[index].start && before < end && after >= end
        }
    }

    /// The text sent for a voice note: its transcript, or, once transcribing has failed, a line that
    /// says so (it was left out, and the end card said "No notes this time"). Nil while transcribing.
    public static func noteText(_ text: String?, isTranscribing: Bool) -> String? {
        text ?? (isTranscribing ? nil : "(A voice note that couldn't be turned into text: listen to it in Lectern.)")
    }

    /// Whether a short spoken answer is really "skip" or "next" (English or Spanish): that answer is
    /// dropped and the topic counts as skipped. The command must be the last word, give or take a
    /// "one" or "please" ("next one", "skip please"): a skip word anywhere in three words took
    /// "el siguiente paso" ("the next step") for a skip, and "paso" (I pass) ends such phrases too.
    public static func isSkip(_ text: String?) -> Bool {
        var words = Self.words(text)
        guard (1...3).contains(words.count) else { return false }
        let trailing: Set = ["one", "please", "it", "this", "esto", "eso"]
        if words.count > 1, let last = words.last, trailing.contains(last) { words.removeLast() }
        let skipWords: Set = ["skip", "next", "pass", "siguiente", "saltar", "salta", "pasa"]
        return words.last.map(skipWords.contains) ?? false
    }

    /// Only a live recording treats a closing "skip" as a request to discard a longer take.
    public static func endsWithSkip(_ text: String?) -> Bool {
        isSkip(text) || words(text).last == "skip"
    }

    /// Words that, said last, end a hands-free note and save it ("…that's my note. Save.").
    static let saveWords: Set = ["save", "done", "guardar", "guarda", "listo", "lista"]

    private static func words(_ text: String?) -> [String] {
        (text ?? "").lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
    }

    /// Whether the person ended with "save" or "done" (English or Spanish), to save the note now.
    public static func endsWithSave(_ text: String?) -> Bool {
        words(text).last.map(saveWords.contains) ?? false
    }

    /// Whether the person ended with "try again" ("try it again", "start again", "start over", or
    /// just "again"; "otra vez", "de nuevo", "repetir"): the take is thrown away and the mic records
    /// again. Only the exact pair "try again" counted before, so "try it again" did nothing.
    public static func endsWithRetry(_ text: String?) -> Bool {
        let words = Self.words(text)
        guard let last = words.last else { return false }
        let before = words.dropLast().last
        switch last {
        case "retry", "reintentar", "reintenta": return true
        case "try": return before == "re"
        case "again": return words.count == 1 || ["try", "it", "start", "that", "do"].contains(before ?? "")
        case "over": return before == "start"
        case "vez": return before == "otra"
        case "nuevo": return before == "de"
        case "repetir", "repite", "repito": return words.count <= 3
        default: return false
        }
    }

    /// The note without its closing "save" or "done", so the command isn't sent to the AI as part of it.
    /// Nil when nothing else was said.
    public static func withoutSaveCommand(_ text: String?) -> String? {
        guard let text else { return nil }
        guard endsWithSave(text) else { return text }
        var trimmed = Substring(text)
        // Drop trailing punctuation and spaces, then the last word, then what is left dangling.
        while let last = trimmed.last, !last.isLetter { trimmed.removeLast() }
        while let last = trimmed.last, last.isLetter { trimmed.removeLast() }
        while let last = trimmed.last, !last.isLetter, !last.isNumber, !".?!".contains(last) { trimmed.removeLast() }
        let result = trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? nil : result
    }

    /// Prefer the full recording. Keep live speech if file recognition fails or only hears a command.
    public static func noteTranscript(file: String?, live: [String], handsFree: Bool) -> String? {
        func content(_ raw: String?) -> String? {
            guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
            guard handsFree else { return text }
            guard !isSkip(text) else { return nil }
            return withoutSaveCommand(text)
        }
        if let result = content(file) { return result }
        return live.compactMap { content($0) }.max { $0.count < $1.count }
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
