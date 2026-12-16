import Foundation

/// What "Check my answers with AI" and "Send my notes to AI" share: a prompt that tells any AI who is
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
        /// The topics whose entry is a free note (Lectern mode) rather than an answer (Quiz me).
        public let notes: Set<Int>

        public init(title: String, topics: [EpisodeMarker], cues: [TranscriptCue], duration: TimeInterval,
                    answers: [Int: String?], notes: Set<Int> = []) {
            self.title = title
            self.topics = topics
            self.cues = cues
            self.duration = duration
            self.answers = answers
            self.notes = notes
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
            default: "Check My Answers with AI"
            }
        }
    }

    public static func contents(_ episodes: [Episode]) -> Contents {
        var contents = Contents()
        for episode in episodes {
            for index in spokenTopics(episode) {
                if episode.notes.contains(index) { contents.notes += 1 } else { contents.answers += 1 }
            }
        }
        return contents
    }

    /// How many answers and notes the report would hold.
    public static func answerCount(_ episodes: [Episode]) -> Int { contents(episodes).total }

    /// The prompt for what the report holds: graded answers, notes to act on, or both.
    public static func prompt(for contents: Contents) -> String {
        let hasAnswers = contents.answers > 0, hasNotes = contents.notes > 0
        let asked = "asked me \"\(question)\" and I answered out loud"
        let noted = "I spoke a short note about the topic, hands-free"
        let paused = switch (hasAnswers, hasNotes) {
        case (true, true): "paused. In some parts it \(asked) (\"My answer\"); in others \(noted) (\"My note\")"
        case (false, true): "paused and \(noted)"
        default: "paused and \(asked)"
        }
        var sections = ["""
        ## Context
        I am a learner studying with Lectern, an audio player. I listened to the podcast episode(s) below. \
        After each topic, the player \(paused). \(hasNotes ? episodeLayout : topicLayout) Everything I said \
        was transcribed by speech recognition, so expect small word errors and read it charitably.
        """]
        if hasAnswers { sections.append(gradingRules) }
        if hasNotes { sections.append(noteRules) }
        sections.append(answerRules(hasAnswers: hasAnswers, hasNotes: hasNotes))
        return sections.joined(separator: "\n\n")
    }

    static let topicLayout = """
    For each topic, you get its title and time, the transcript of that part of the episode (what I heard), \
    and what I said, marked "My answer". Topics I skipped are left out.
    """

    static let episodeLayout = """
    For each episode I spoke about, you get its list of topics (the map), its whole transcript split by \
    topic (what I heard), and what I said after each topic, marked "My answer" or "My note". Topics I \
    skipped have nothing after them. A note can be about its topic or about the whole episode ("quiz me on \
    this whole episode"): use the whole transcript for that, and only the transcript.
    """

    static let gradingRules = """
    ## Grading my answers
    Each "My answer" is free recall: right after hearing the topic, I explained it from memory in my own \
    words. Grade it only against the transcript of its own topic. Judge the ideas, not the wording: short \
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
    Each "My note" is a request to you, a question, or a thought. For example:
    - "Quiz me on this", "test me hard": quiz me on that topic. "Hard" means questions that make me apply \
    or explain the idea, not just recall it.
    - "Add this to my rehearsal", "rehearse this": include the topic in the rehearsal at the end.
    - "I don't get this", "give me more examples": explain it simply, with 2 or 3 new concrete examples \
    (in words; a picture or widget doesn't replace them).
    - "Remind me to review this tomorrow", "next week": put it on the review list with a date. Don't re-teach the topic.
    - A thought, or the idea in my own words: check it against the transcript and correct anything I got wrong.
    - "OK, that made sense": nothing to do; say so in one line.
    - "Quiz me on the whole episode", "summarise this episode": use that episode's whole transcript.
    Scope: a playlist holds episodes, and each episode is split into topics. A note applies to its topic, \
    or to its whole episode when it says so; never to other episodes or the whole playlist, so don't mix \
    episodes in one answer.
    Do only what each note asks.
    """

    static func answerRules(hasAnswers: Bool, hasNotes: Bool) -> String {
        var steps = [
            "Start with a short plan: one line per topic saying what you'll do with it.",
            "Go topic by topic, with the topic's title as a heading."
                + (hasAnswers ? " Grade each answer." : "")
                + (hasNotes ? " Do what each note asks; for a quiz or rehearsal, just say it's coming at the end." : "")
                + " Use that topic's transcript as the main source. Anything you add that isn't in it (a fact, an example,"
                + " an analogy) gets a short \"not from the episode\"."
                + " If something I said is unclear, make your best guess and say what you assumed.",
        ]
        if hasAnswers {
            steps.append("Sum up my answers: my average for each of Completeness, Accuracy and Understanding, and the topics I "
                         + "should listen to again.")
        }
        if hasNotes {
            steps.append("If I asked for reminders or reviews, add a \"To review\" list (in my language): topic, date "
                         + "(counting from today) and what to review. A quiz I asked for on a later day goes on this list, "
                         + "not in today's practice. Only say a reminder is set if you really set it; otherwise say in "
                         + "one line that you can't, and make the list easy to copy.")
        }
        let practice = hasNotes
            ? "every quiz and rehearsal I asked for" + (hasAnswers ? ", plus one follow-up question per graded answer" : "")
            : "one follow-up question per answer, to check I really understood"
        steps.append("Then practise with me, one episode at a time, each question about one topic or one episode: \(practice). "
                     + (hasNotes && !hasAnswers
                        ? "If I asked for no quiz or rehearsal, skip the practice and end with one line offering it. "
                        : "")
                     + (hasNotes ? "Use 2 or 3 questions per quiz or rehearsal topic (more for a hard quiz). " : "")
                     + "Base every question on the transcript"
                     + (hasNotes ? "; a hard question may use a new scenario but is still short and asks one thing. " : ". ")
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
            guard !spoken.isEmpty else { continue }
            parts.append("### Episode: \(episode.title)")
            if episode.notes.isEmpty {
                parts.append(contentsOf: spoken.map { topicPart(episode, $0) })
            } else {
                parts.append(wholeEpisode(episode, spoken: spoken))
            }
        }
        parts.append("---\nThat's everything. Now go through it as described at the top, topic by topic.")
        return parts.joined(separator: "\n\n") + "\n"
    }

    private static func topicPart(_ episode: Episode, _ index: Int) -> String {
        let start = episode.topics[index].start
        let end = index + 1 < episode.topics.count ? episode.topics[index + 1].start : episode.duration
        let text = episode.cues.filter { $0.start < end && $0.end > start }.map(\.text).joined(separator: " ")
        let said = answerText(episode, index) ?? ""
        let spoken = episode.notes.contains(index) ? "My note: \(said)" : "Question: \(question)\nMy answer: \(said)"
        return """
        #### Topic \(index + 1): \(episode.topics[index].title) \
        [\(TopicPrompt.clock(start))–\(TopicPrompt.clock(end))]

        Transcript:
        \(text.isEmpty ? "(no transcript for this part)" : text)

        \(spoken)
        """
    }

    /// An episode with notes: the topic map, the whole transcript split by topic, and what was said, so
    /// a note about the whole episode has everything it needs. Without topics, the transcript comes whole.
    private static func wholeEpisode(_ episode: Episode, spoken: [Int]) -> String {
        let ranges = episode.topics.indices.map { index in
            (start: episode.topics[index].start,
             end: index + 1 < episode.topics.count ? episode.topics[index + 1].start : episode.duration)
        }
        let map = episode.topics.indices.map { index in
            "\(index + 1). \(episode.topics[index].title) [\(TopicPrompt.clock(ranges[index].start))–"
                + "\(TopicPrompt.clock(ranges[index].end))]"
        }
        let transcript: [String] = ranges.isEmpty
            ? [episode.cues.map(\.text).joined(separator: " ")]
            : ranges.indices.map { index in
                let text = episode.cues.filter { $0.start < ranges[index].end && $0.end > ranges[index].start }
                    .map(\.text).joined(separator: " ")
                return "[Topic \(index + 1): \(episode.topics[index].title)]\n"
                    + (text.isEmpty ? "(no transcript for this part)" : text)
            }
        let said = spoken.map { index in
            let text = answerText(episode, index) ?? ""
            let what = episode.notes.contains(index) ? "My note: \(text)" : "Question: \(question) My answer: \(text)"
            return "- Topic \(index + 1), \(episode.topics[index].title). \(what)"
        }
        return """
        #### Topics
        \(map.isEmpty ? "(this episode has no topics)" : map.joined(separator: "\n"))

        #### Transcript
        \(transcript.joined(separator: "\n\n"))

        #### What I said
        \(said.joined(separator: "\n"))
        """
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
