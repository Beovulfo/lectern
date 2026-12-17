import Foundation

extension Quiz {
    /// The topics to pause after; an episode with none is one topic, named after the episode.
    public static func pauseTopics(_ topics: [EpisodeMarker], episode: String) -> [EpisodeMarker] {
        topics.count > 1 ? topics : [EpisodeMarker(title: episode, start: 0)]
    }

    /// One episode's export for one mode, built from what is saved (its notes file and the kept
    /// answers), for the AI connector. The same `report` as the in-app button, so the same
    /// eval-tested prompt. `.quiz`: what "Evaluate My Answers with AI" sends, Recall answers only.
    /// `.notes`: what "Send My Notes to AI" sends, Lectern-mode notes and the episode's own voice
    /// notes. nil when there is nothing of that kind.
    /// `episode` gives the title, topics, transcript and length; its answers are ignored.
    /// `playlist` names the playlist, as the in-app button does.
    public static func studySession(_ kind: QuizMode.Kind, of episode: Episode, notes: [VoiceNoteEntry],
                                    answers allAnswers: [QuizSession.Answer], playlist: String? = nil,
                                    date: Date = .now) -> String? {
        let answerIDs = Set(allAnswers.map(\.noteID))
        let answers = allAnswers.filter { $0.kind == kind }
        let ownNotes = kind != .notes ? [] : notes.filter { !$0.isBookmark && !answerIDs.contains($0.id) }.compactMap { entry in
            noteText(entry.text, isTranscribing: entry.isTranscribing).map { LearnerNote(moment: entry.position, text: $0) }
        }
        var texts: [Int: String?] = [:]
        var noteTopics = Set<Int>()
        var saidAt: [Int: TimeInterval] = [:]
        for answer in answers {
            guard let entry = notes.first(where: { $0.id == answer.noteID }) else { continue }
            texts[answer.topicIndex] = noteText(entry.text, isTranscribing: entry.isTranscribing)
            saidAt[answer.topicIndex] = entry.position
            if answer.kind == .notes { noteTopics.insert(answer.topicIndex) }
        }
        let session = Episode(title: episode.title, topics: pauseTopics(episode.topics, episode: episode.title),
                              cues: episode.cues, duration: episode.duration, answers: texts, notes: noteTopics,
                              saidAt: saidAt, ownNotes: ownNotes)
        guard answerCount([session]) > 0 else { return nil }
        return report([session], playlist: playlist, date: date)
    }
}
