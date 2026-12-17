import Foundation

extension Quiz {
    /// The topics to pause after; an episode with none is one topic, named after the episode.
    public static func pauseTopics(_ topics: [EpisodeMarker], episode: String) -> [EpisodeMarker] {
        topics.count > 1 ? topics : [EpisodeMarker(title: episode, start: 0)]
    }

    /// One episode's "Send to AI" text, built from what is saved (its notes file and the kept
    /// answers), for the AI connector. The same `report` as the in-app export, so the same
    /// eval-tested prompt: nil when the episode has no answer or note to act on.
    public static func studySession(title: String, topics: [EpisodeMarker], cues: [TranscriptCue],
                                    duration: TimeInterval, notes: [VoiceNoteEntry],
                                    answers: [QuizSession.Answer], date: Date = .now) -> String? {
        let answerIDs = Set(answers.map(\.noteID))
        let ownNotes = notes.filter { !$0.isBookmark && !answerIDs.contains($0.id) }.compactMap { entry in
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
        let episode = Episode(title: title, topics: pauseTopics(topics, episode: title), cues: cues,
                              duration: duration, answers: texts, notes: noteTopics, saidAt: saidAt,
                              ownNotes: ownNotes)
        guard answerCount([episode]) > 0 else { return nil }
        return report([episode], date: date)
    }
}
