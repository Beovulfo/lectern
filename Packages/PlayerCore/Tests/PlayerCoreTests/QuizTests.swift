import Foundation
import Testing
@testable import PlayerCore

struct QuizTests {
    let topics = [
        EpisodeMarker(title: "Why cramming feels good", start: 0),
        EpisodeMarker(title: "Blocked vs interleaved", start: 100),
    ]

    @Test func stopsWhenPlaybackReachesATopicsEnd() {
        #expect(Quiz.topicEnded(from: 99.6, to: 100.1, in: topics, duration: 300) == 0)
        #expect(Quiz.topicEnded(from: 298.8, to: 299.2, in: topics, duration: 300) == 1, "a second before the end")
        #expect(Quiz.topicEnded(from: 120, to: 120.5, in: topics, duration: 300) == nil)
    }

    @Test func jumpsAndRewindsDoNotStop() {
        #expect(Quiz.topicEnded(from: 10, to: 150, in: topics, duration: 300) == nil)
        #expect(Quiz.topicEnded(from: 101, to: 99, in: topics, duration: 300) == nil)
        #expect(Quiz.topicEnded(from: 99.6, to: 100.1, in: [topics[0]], duration: 300) == nil, "one topic is none")
    }

    @Test func answeringMovesOnAndShowsResultsAfterTheLastTopic() {
        var session = QuizSession()
        session.prompt = .init(chapterID: "a.mp3", topicIndex: 0, title: "Why", isLast: false)
        session.answer(noteID: "n1")
        #expect(session.prompt == nil)
        #expect(!session.showsResults)
        session.prompt = .init(chapterID: "a.mp3", topicIndex: 1, title: "Blocked", isLast: true)
        session.answer(noteID: "n2")
        #expect(session.showsResults)
        #expect(session.answers.map(\.noteID) == ["n1", "n2"])
        session.prompt = .init(chapterID: "a.mp3", topicIndex: 1, title: "Blocked", isLast: true)
        session.answer(noteID: "n3")
        #expect(session.answers.map(\.noteID) == ["n1", "n3"], "answering again replaces the answer")
    }

    @Test func reportHasEachAnsweredTopicsTranscriptQuestionAndAnswer() {
        let cues = [
            TranscriptCue(start: 0, end: 50, text: "Cramming feels fluent."),
            TranscriptCue(start: 50, end: 100, text: "But it fades fast."),
            TranscriptCue(start: 100, end: 200, text: "Interleaving mixes problem types."),
        ]
        let report = Quiz.report([Quiz.Episode(
            title: "Interleaving", topics: topics, cues: cues, duration: 300,
            answers: [1: "Mixing types helps you pick the method.", 0: "Cramming fades."]
        )])
        #expect(report.hasPrefix("Context: I am a learner"), "the AI first learns who is speaking")
        #expect(report.contains("You are my tutor."))
        #expect(report.contains("# Episode: Interleaving"))
        #expect(report.contains("""
        ## Topic 1: Why cramming feels good [0:00–1:40]

        Transcript:
        Cramming feels fluent. But it fades fast.

        Question: What did you just learn?

        My answer: Cramming fades.
        """))
        #expect(report.contains("## Topic 2: Blocked vs interleaved [1:40–5:00]"))
        #expect(report.contains("My answer: Mixing types helps you pick the method."))
        #expect(!report.contains("Interleaving mixes problem types. But"), "each topic only gets its own part")
    }

    @Test func reportLeavesOutEmptyAndPendingAnswers() {
        let episode = Quiz.Episode(title: "E", topics: topics, cues: [], duration: 300, answers: [0: "  ", 1: nil])
        #expect(!Quiz.report([episode]).contains("## Topic"))
        #expect(Quiz.answerCount([episode]) == 0)
    }

    @Test func reportLeavesOutEpisodesWithoutAnswers() {
        let report = Quiz.report([Quiz.Episode(title: "Other", topics: topics, cues: [], duration: 300, answers: [:])])
        #expect(!report.contains("Other"))
    }

    @Test func notesReportGivesContextAndTheNotesWithoutAQuestion() {
        let cues = [TranscriptCue(start: 0, end: 100, text: "Cramming feels fluent.")]
        let report = Quiz.report([Quiz.Episode(
            title: "Interleaving", topics: topics, cues: cues, duration: 300,
            answers: [0: "Quiz me on this tomorrow."]
        )], kind: .notes, playlist: "Learning science")
        #expect(report.hasPrefix("Context: I am a learner"))
        #expect(report.contains("recorded a short spoken note"))
        #expect(report.contains("quiz me on this"), "the AI is told notes can be requests")
        #expect(report.contains("Playlist: Learning science"))
        #expect(report.contains("Cramming feels fluent.\n\nMy note: Quiz me on this tomorrow."))
        #expect(!report.contains("Question: What did you just learn?"))
        #expect(!report.contains("You are my tutor."))
    }

    @Test func modesSplitIntoKindAndHandsFree() {
        #expect(QuizMode(kind: .notes, handsFree: true) == .notesHandsFree)
        #expect(QuizMode(kind: .quiz, handsFree: false) == .afterTopic)
        #expect(QuizMode(kind: .off, handsFree: true) == .off)
        #expect(QuizMode.handsFree.kind == .quiz && QuizMode.handsFree.opensMic)
        #expect(QuizMode.notes.kind == .notes && !QuizMode.notes.opensMic)
        #expect(QuizMode.notesHandsFree.label == "Notes after each topic, hands-free")
    }

    @Test func spokenSkipIsRecognised() {
        #expect(Quiz.isSkip("Skip."))
        #expect(Quiz.isSkip("next one"))
        #expect(Quiz.isSkip("Siguiente"))
        #expect(!Quiz.isSkip("The next step is to mix problem types"))
        #expect(!Quiz.isSkip(""))
        #expect(!Quiz.isSkip(nil))
    }

    @Test func chimeIsAValidWAV() {
        let wav = Quiz.chimeWAV(sampleRate: 8000)
        #expect(wav.prefix(4) == Data("RIFF".utf8))
        #expect(wav.count == 44 + Int(0.55 * 8000) * 2)
    }
}
