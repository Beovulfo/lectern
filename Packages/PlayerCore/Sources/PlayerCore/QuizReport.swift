import Foundation

/// A voice note recorded while listening, outside Recall and Lectern mode: when, and what was said.
public struct LearnerNote: Equatable, Sendable {
    public let moment: TimeInterval
    public let text: String

    public init(moment: TimeInterval, text: String) {
        self.moment = moment
        self.text = text
    }
}

/// What "Evaluate My Answers with AI" and "Send my notes to AI" share: a prompt that tells any AI who is
/// speaking, what the material is and what to do, then each topic's transcript with the answer or note.
extension Quiz {
    /// One episode's part of the report: its topics, transcript, and what was said after each topic.
    public struct Episode: Equatable, Sendable {
        public let title: String
        public let topics: [EpisodeMarker]
        public let cues: [TranscriptCue]
        public let duration: TimeInterval
        /// What was said by topic index; nil while it is still being transcribed.
        public let answers: [Int: String?]
        /// The topics whose entry is a free note (Lectern mode) rather than an answer (Recall).
        public let notes: Set<Int>
        /// When each entry was said, as a position in the episode; the topic's end if not given.
        public let saidAt: [Int: TimeInterval]
        /// Voice notes recorded with the dock's mic while listening, with no pause asking for them.
        public let ownNotes: [LearnerNote]

        public init(title: String, topics: [EpisodeMarker], cues: [TranscriptCue], duration: TimeInterval,
                    answers: [Int: String?], notes: Set<Int> = [], saidAt: [Int: TimeInterval] = [:],
                    ownNotes: [LearnerNote] = []) {
            self.title = title
            self.topics = topics
            self.cues = cues
            self.duration = duration
            self.answers = answers
            self.notes = notes
            self.saidAt = saidAt
            self.ownNotes = ownNotes.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                .sorted { $0.moment < $1.moment }
        }

        func end(of index: Int) -> TimeInterval {
            index + 1 < topics.count ? topics[index + 1].start : duration
        }
    }

    /// Which kinds of entries a report holds, for its prompt and its button.
    public struct Contents: Equatable, Sendable {
        public var answers = 0
        public var notes = 0
        public var total: Int { answers + notes }

        /// The button: the same words whether it's in the menu or on the card.
        public var actionTitle: String {
            switch (answers > 0, notes > 0) {
            case (true, true): "Send Answers and Notes to AI"
            case (false, true): "Send My Notes to AI"
            default: "Evaluate My Answers with AI"
            }
        }
    }

    public static func contents(_ episodes: [Episode]) -> Contents {
        var contents = Contents()
        for episode in episodes {
            for index in spokenTopics(episode) {
                if episode.notes.contains(index) { contents.notes += 1 } else { contents.answers += 1 }
            }
            contents.notes += episode.ownNotes.count
        }
        return contents
    }

    /// How many answers and notes the report would hold.
    public static func answerCount(_ episodes: [Episode]) -> Int { contents(episodes).total }

    /// The prompt for what the report holds: graded answers, notes to act on, or both.
    public static func prompt(for contents: Contents) -> String {
        let hasAnswers = contents.answers > 0, hasNotes = contents.notes > 0
        let asked = "asked me \"\(question)\" and I answered out loud"
        let noted = "I spoke a short note about the chapter, hands-free"
        let paused = switch (hasAnswers, hasNotes) {
        case (true, true):
            "paused. In some parts it \(asked) (\"Learner's answer\"); in others \(noted) (\"Learner's note\")"
        case (false, true): "paused and \(noted)"
        default: "paused and \(asked)"
        }
        var sections = ["""
        ## Context
        I am a learner studying with Lectern, an audio player. I listened to the podcast episode(s) below. \
        After each chapter, the player \(paused). \(hasNotes ? episodeLayout : topicLayout) \(timeline) \
        Everything I said was transcribed by speech recognition, so expect small word errors and read it \
        charitably.
        """]
        if hasAnswers { sections.append(gradingRules) }
        if hasNotes { sections.append(noteRules) }
        sections.append(answerRules(hasAnswers: hasAnswers, hasNotes: hasNotes))
        return sections.joined(separator: "\n\n")
    }

    static let timeline = """
    Every line starts with its time, a position in the episode (m:ss), then who is speaking: "Episode" \
    is the transcript (what I heard), "Lectern" is the player's question, and "Learner's answer" or \
    "Learner's note" is what I said, right after its chapter. What I said refers to what I heard up to that \
    moment.
    """

    static let topicLayout = """
    For each chapter, you get its title and time, the transcript of that part of the episode (what I heard), \
    and what I said, marked "Learner's answer". Chapters I skipped are left out.
    """

    static let episodeLayout = """
    For each episode I spoke about, you get its list of chapters (the map), then its whole transcript split \
    by chapter (what I heard), with what I said placed where I said it, marked "Learner's answer" or \
    "Learner's note". \
    Chapters I skipped have nothing after them. A note can be about its chapter or about the whole episode ("quiz me on \
    this whole episode"): use the whole transcript for that, and only the transcript. Some notes I \
    recorded on my own while listening, with no question before them: treat them the same way.
    """

    static let gradingRules = """
    ## Grading my answers
    Each "Learner's answer" is free recall: right after hearing the chapter, I explained it from memory in \
    my own words. Grade it only against the transcript of its own chapter. Judge the ideas, not the wording: short \
    answers and spoken style are fine.
    For each answer:
    1. Key points: list the 2 to 5 key points of that part of the transcript, each marked covered or missed.
    2. Scores, each a whole number from 0 to 5:
       - Completeness: how many of the key points I covered.
       - Accuracy: whether what I said is right. Quote the transcript for anything wrong or distorted; \
    5 if nothing was wrong, even if I said little.
       - Understanding: whether I explained why or how, not just named terms.
    3. One line: the most important thing I missed.
    """

    static let noteRules = """
    ## What my notes mean
    Each "Learner's note" is a request to you, a question, or a thought. For example:
    - "Quiz me on this", "test me hard": quiz me on that chapter. "Hard" means questions that make me apply \
    or explain the idea, not just recall it.
    - "Add this to my rehearsal", "rehearse this": include the chapter in the rehearsal at the end.
    - "I don't get this", "give me more examples": explain it simply, with 2 or 3 new concrete examples \
    (in words; a picture or widget doesn't replace them).
    - "Remind me to review this tomorrow", "next week": put it on the review list with a date. Don't re-teach the chapter.
    - A thought, or the idea in my own words: check it against the transcript and correct anything I got wrong.
    - "OK, that made sense": nothing to do; say so in one line.
    - "Quiz me on the whole episode", "summarise this episode": use that episode's whole transcript.
    Scope: a playlist holds episodes, and each episode is split into chapters. A note applies to its chapter, \
    or to its whole episode when it says so; never to other episodes or the whole playlist, so don't mix \
    episodes in one answer, not even in an example or analogy.
    Do only what each note asks.
    """

    static func answerRules(hasAnswers: Bool, hasNotes: Bool) -> String {
        var steps = [
            hasNotes
                ? "Start with a list of every request in my notes, in order: time, chapter and what I asked. A note "
                    + "can hold more than one (a quiz and a reminder). Then act on every item on that list."
                : "Start with a short plan: one line per chapter saying what you'll do with it.",
            "Go chapter by chapter, with the chapter's title as a heading."
                + (hasAnswers ? " Grade each answer." : "")
                + (hasNotes ? " Do what each note asks; for a quiz or rehearsal, just say it's coming at the end." : "")
                + " Use that chapter's transcript as the main source. Anything you add that isn't in it (a fact, an example,"
                + " an analogy, even a short comparison inside a sentence) gets \"(not from the episode)\" right after it,"
                + " in the practice too."
                + " If something I said is unclear, make your best guess and say what you assumed.",
        ]
        if hasAnswers {
            steps.append("Sum up my answers: my average for each of Completeness, Accuracy and Understanding, and the chapters I "
                         + "should listen to again.")
        }
        if hasNotes {
            steps.append("If I asked for reminders or reviews, add a \"To review\" list (in my language): chapter, date "
                         + "(counting from today) and what to review. A quiz I asked for on a later day goes on this list, "
                         + "not in today's practice. Only say a reminder is set if you really set it; otherwise say in "
                         + "one line that you can't, and make the list easy to copy.")
        }
        if hasNotes {
            steps.append("Check your list, and write the check out: one line per request, marked done above or "
                         + "coming up in the practice below.")
        }
        let practice = hasNotes
            ? "every quiz and rehearsal I asked for" + (hasAnswers ? ", plus one follow-up question per graded answer" : "")
            : "one follow-up question per answer, to check I really understood"
        steps.append("Then practise with me, one episode at a time, each question about one chapter or one episode: \(practice). "
                     + (hasNotes && !hasAnswers
                        ? "If I asked for no quiz or rehearsal, skip the practice and end with one line offering it. "
                        : "")
                     + (hasNotes ? "Use 2 or 3 questions per quiz or rehearsal chapter (more for a hard quiz). " : "")
                     + "Base every question on the transcript. Every question asks one thing, never two joined by \"and\""
                     + (hasNotes ? "; a hard question may use a new scenario, but the whole question, "
                        + "scenario included, is at most two sentences, with nothing after it. " : ". ")
                     + "Ask one question at a time, wait for my answer, give short feedback, then ask the next. "
                     + "Start with the first question now. When it's done, tell me in one line what to review again.")

        let numbered = steps.enumerated().map { "\($0.offset + 1). \($0.element)" }
        return "## How to answer\n" + numbered.joined(separator: "\n") + "\n\n" + styleRules
    }

    /// How to sound: short and plain, so a quiz or rehearsal flows, by text or by voice.
    static let styleRules = """
    ## Style
    - Reply in the language of what I said, in plain words, like a good tutor talking to me.
    - Be concise: short sentences, no long introductions, no recaps of what I just said, no filler or \
    praise ("Great question!", "Absolutely", "delve", "it's important to note").
    - In the practice, keep each question to one or two sentences and each piece of feedback to one or \
    two sentences: right or not, and why, then the next question.
    """

    /// The text for the AI: the prompt, then for each episode and topic spoken about, the topic's
    /// transcript and what was said (with the question, for an answer). Skipped topics and empty entries
    /// (silence, or not transcribed yet) are left out: not every topic is worth a question.
    public static func report(_ episodes: [Episode], playlist: String? = nil, date: Date? = nil) -> String {
        let contents = contents(episodes)
        var parts = [prompt(for: contents)]
        var about = [contents.notes > 0 ? "## My study session" : "## My answers"]
        if let date { about.append("Today: \(day(date))") }
        if let playlist, !playlist.isEmpty { about.append("Playlist: \(playlist)") }
        parts.append(about.joined(separator: "\n"))
        for episode in episodes {
            let spoken = spokenTopics(episode)
            guard !spoken.isEmpty || !episode.ownNotes.isEmpty else { continue }
            parts.append("### Episode: \(episode.title)")
            if episode.notes.isEmpty, episode.ownNotes.isEmpty {
                parts.append(contentsOf: spoken.map { topicPart(episode, $0) })
            } else {
                parts.append(wholeEpisode(episode, spoken: spoken))
            }
        }
        parts.append("---\nThat's everything. Now go through it as described at the top, chapter by chapter.")
        return parts.joined(separator: "\n\n") + "\n"
    }

    private static func topicPart(_ episode: Episode, _ index: Int) -> String {
        let start = episode.topics[index].start, end = episode.end(of: index)
        return """
        #### Chapter \(index + 1): \(episode.topics[index].title) \
        [\(span(start, end))]

        Transcript:
        \(timed(episode.cues, from: start, to: end))

        \(spokenLine(episode, index))
        """
    }

    /// An episode with notes: the topic map, the whole transcript split by topic, and what was said, so
    /// a note about the whole episode has everything it needs. Without topics, the transcript comes whole.
    private static func wholeEpisode(_ episode: Episode, spoken: [Int]) -> String {
        let map = episode.topics.indices.map { index in
            "\(index + 1). \(episode.topics[index].title) [\(span(episode.topics[index].start, episode.end(of: index)))]"
        }
        let transcript: [String] = episode.topics.isEmpty
            ? [timed(episode.cues, from: 0, to: .infinity, notes: episode.ownNotes)]
            : episode.topics.indices.map { index in
                let start = episode.topics[index].start, end = episode.end(of: index)
                let isLast = index == episode.topics.count - 1
                let own = episode.ownNotes.filter { ($0.moment > start || index == 0) && ($0.moment <= end || isLast) }
                var part = "[Chapter \(index + 1): \(episode.topics[index].title)]\n"
                    + timed(episode.cues, from: start, to: end, notes: own)
                if spoken.contains(index) { part += "\n\n" + spokenLine(episode, index) }
                return part
            }
        return """
        #### Chapters
        \(map.isEmpty ? "(this episode has no chapters)" : map.joined(separator: "\n"))

        #### Transcript, with what I said
        \(transcript.joined(separator: "\n\n"))
        """
    }

    /// What was said after a topic, with the moment: "[4:20] Learner's note: …".
    private static func spokenLine(_ episode: Episode, _ index: Int) -> String {
        let said = answerText(episode, index) ?? ""
        let moment = TopicPrompt.clock(episode.saidAt[index] ?? episode.end(of: index))
        return episode.notes.contains(index)
            ? "[\(moment)] Lectern: \(notesQuestion)\n[\(moment)] Learner's note: \(said)"
            : "[\(moment)] Lectern: \(question)\n[\(moment)] Learner's answer: \(said)"
    }

    /// "0:14–0:20", or "0:14–end" when the episode's length isn't known.
    private static func span(_ start: TimeInterval, _ end: TimeInterval) -> String {
        "\(TopicPrompt.clock(start))–" + (end > start ? TopicPrompt.clock(end) : "end")
    }

    /// The transcript between two moments, in timed paragraphs of about 30 seconds: "[1:05] Episode: …".
    /// Notes recorded while listening go in at their moment: "[2:10] Learner's note: …".
    static func timed(_ cues: [TranscriptCue], from start: TimeInterval, to end: TimeInterval,
                      notes: [LearnerNote] = []) -> String {
        var paragraphs: [(start: TimeInterval, text: [String])] = []
        for cue in cues where cue.start < end && cue.end > start {
            if let last = paragraphs.last, cue.start - last.start < 30 {
                paragraphs[paragraphs.count - 1].text.append(cue.text)
            } else {
                paragraphs.append((max(cue.start, start), [cue.text]))
            }
        }
        var lines = paragraphs.map { paragraph in
            let text = paragraph.text.joined(separator: " ")
            return (at: paragraph.start, text: "[\(TopicPrompt.clock(paragraph.start))] Episode: \(text)")
        }
        if lines.isEmpty { lines.append((start, "(no transcript for this part)")) }
        for note in notes {
            let index = lines.firstIndex { $0.at > note.moment } ?? lines.count
            lines.insert((note.moment, "[\(TopicPrompt.clock(note.moment))] Learner's note: \(note.text)"), at: index)
        }
        // A blank line between paragraphs and notes, the same spacing as around the pause lines.
        return lines.map(\.text).joined(separator: "\n\n")
    }

    private static func spokenTopics(_ episode: Episode) -> [Int] {
        episode.answers.keys.sorted().filter { index in
            episode.topics.indices.contains(index) && !(answerText(episode, index) ?? "").isEmpty
        }
    }

    private static func answerText(_ episode: Episode, _ index: Int) -> String? {
        (episode.answers[index] ?? nil)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// "Wednesday 16 December 2026": a weekday, so "tomorrow" and "next week" in a note have a date.
    static func day(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEEE d MMMM yyyy"
        return formatter.string(from: date)
    }
}
