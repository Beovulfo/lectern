import Foundation
import Testing
@testable import PlayerCore

struct QuizTests {
    let topics = [
        EpisodeMarker(title: "Why cramming feels good", start: 0),
        EpisodeMarker(title: "Blocked vs interleaved", start: 100),
    ]

    /// A note that couldn't be transcribed is still sent, as a line saying so; one being transcribed waits.
    @Test func untranscribedNotesStillCount() {
        #expect(Quiz.noteText("Hello", isTranscribing: false) == "Hello")
        #expect(Quiz.noteText(nil, isTranscribing: true) == nil)
        #expect(Quiz.noteText(nil, isTranscribing: false)?.contains("couldn't be turned into text") == true)
    }

    @Test func stopsWhenPlaybackReachesATopicsEnd() {
        #expect(Quiz.topicEnded(from: 99.6, to: 100.1, in: topics, duration: 300) == 0)
        #expect(Quiz.topicEnded(from: 298.8, to: 299.2, in: topics, duration: 300) == 1, "a second before the end")
        #expect(Quiz.topicEnded(from: 120, to: 120.5, in: topics, duration: 300) == nil)
    }

    @Test func jumpsAndRewindsDoNotStop() {
        #expect(Quiz.topicEnded(from: 10, to: 150, in: topics, duration: 300) == nil)
        #expect(Quiz.topicEnded(from: 101, to: 99, in: topics, duration: 300) == nil)
        #expect(Quiz.topicEnded(from: 298.8, to: 299.2, in: [topics[0]], duration: 300) == 0,
                "an episode without chapters is one chapter: it pauses at its end")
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

    @Test func answersAreKeptBetweenLaunchesWithNoTimeLimit() {
        let answers = [
            QuizSession.Answer(chapterID: "a.mp3", topicIndex: 0, noteID: "old", kind: .notes,
                               date: Date(timeIntervalSince1970: 1_700_000_000)),
            QuizSession.Answer(chapterID: "a.mp3", topicIndex: 1, noteID: "new", kind: .quiz,
                               date: Date(timeIntervalSince1970: 1_800_000_000)),
        ]
        let kept = QuizSession.savedAnswers(from: QuizSession.data(for: answers))
        #expect(kept == answers, "what was said can still be sent after a relaunch, however long ago")
        #expect(QuizSession.savedAnswers(from: nil).isEmpty)
        #expect(QuizSession.savedAnswers(from: Data("nonsense".utf8)).isEmpty)
        #expect(QuizSession(mode: .notesHandsFree, answers: kept).answers.first?.kind == .notes)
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
        #expect(report.hasPrefix("## Context\nI am a learner"), "the AI first learns who is speaking")
        #expect(report.contains("## Grading my answers"))
        #expect(report.contains("free recall") && report.contains("Completeness") && report.contains("Accuracy")
                && report.contains("Understanding"), "recall is graded on separate criteria")
        #expect(!report.contains("## What my notes mean"), "no note rules without notes")
        #expect(report.contains("### Episode: Interleaving"))
        #expect(report.contains("""
        #### Chapter 1: Why cramming feels good [0:00–1:40]

        Transcript:
        [0:00] Episode: Cramming feels fluent.

        [0:50] Episode: But it fades fast.

        [1:40] Lectern: What did you just learn?
        [1:40] Learner's answer: Cramming fades.
        """), "a timed transcript, and the answer anchored at the moment it was said")
        #expect(report.contains("Every line starts with its time"))
        #expect(report.contains("#### Chapter 2: Blocked vs interleaved [1:40–5:00]"))
        #expect(report.contains("[5:00] Learner's answer: Mixing types helps you pick the method."))
        #expect(!report.contains("Interleaving mixes problem types. But"), "each chapter only gets its own part")
    }

    @Test func reportLeavesOutEmptyAndPendingAnswers() {
        let episode = Quiz.Episode(title: "E", topics: topics, cues: [], duration: 300, answers: [0: "  ", 1: nil])
        #expect(!Quiz.report([episode]).contains("#### Chapter"))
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
            answers: [0: "Quiz me on this tomorrow."], notes: [0]
        )], playlist: "Learning science", date: Date(timeIntervalSince1970: 1_797_422_400))
        #expect(report.hasPrefix("## Context\nI am a learner"))
        #expect(report.contains("Today: Wednesday 16 December 2026"), "so \"tomorrow\" has a date")
        #expect(report.hasSuffix("Now go through it as described at the top, chapter by chapter.\n"))
        #expect(report.contains("I spoke a short note about the chapter, hands-free"))
        #expect(report.contains("Quiz me on this"), "the AI is told notes can be requests")
        #expect(report.contains("Playlist: Learning science"))
        #expect(report.contains("#### Chapters\n1. Why cramming feels good [0:00–1:40]\n2. Blocked vs interleaved [1:40–5:00]"),
                "the whole chapter map, also chapters without a note")
        #expect(report.contains("""
        #### Transcript, with what I said
        [Chapter 1: Why cramming feels good]
        [0:00] Episode: Cramming feels fluent.

        [1:40] Lectern: Anything to note, ask or review later?
        [1:40] Learner's note: Quiz me on this tomorrow.

        [Chapter 2: Blocked vs interleaved]
        (no transcript for this part)
        """), "the note sits in the timeline, right after its chapter")
        #expect(report.contains("whole episode"), "the AI knows notes can be about the whole episode")
        #expect(!report.contains("What did you just learn?"))
        #expect(!report.contains("## Grading my answers"))
        #expect(report.contains("If I asked for no quiz or rehearsal, skip the practice"),
                "notes that ask for no quiz don't start one (eval: explain-again, thoughts-questions)")
        #expect(report.contains("Only say a reminder is set if you really set it"))
        #expect(Quiz.contents([]).actionTitle == "Evaluate My Answers with AI")
    }

    @Test func mixedReportGradesAnswersAndActsOnNotes() {
        let cues = [TranscriptCue(start: 0, end: 300, text: "Spacing beats cramming.")]
        let episodes = [
            Quiz.Episode(title: "One", topics: topics, cues: cues, duration: 300, answers: [0: "Spacing wins."]),
            Quiz.Episode(title: "Two", topics: topics, cues: cues, duration: 300, answers: [1: "Rehearse this."], notes: [1]),
        ]
        let report = Quiz.report(episodes)
        #expect(Quiz.contents(episodes) == Quiz.Contents(answers: 1, notes: 1))
        #expect(Quiz.contents(episodes).actionTitle == "Send Answers and Notes to AI")
        #expect(report.contains("## Grading my answers") && report.contains("## What my notes mean"))
        #expect(report.contains("in others I spoke a short note"))
        #expect(report.contains("[1:40] Learner's answer: Spacing wins."))
        #expect(report.contains("[5:00] Learner's note: Rehearse this."))
        #expect(report.contains("plus one follow-up question per graded answer"))
    }

    @Test func modesSplitIntoKindAndHandsFree() {
        #expect(QuizMode(kind: .notes, handsFree: true) == .notesHandsFree)
        #expect(QuizMode(kind: .quiz, handsFree: false) == .afterTopic)
        #expect(QuizMode(kind: .off, handsFree: true) == .off)
        #expect(QuizMode.handsFree.kind == .quiz && QuizMode.handsFree.opensMic)
        #expect(QuizMode.notes.kind == .notes && !QuizMode.notes.opensMic)
        #expect(QuizMode.notesHandsFree.label == "Lectern mode, hands-free")
    }

    @Test func ownVoiceNotesGoInTheTimelineAtTheirMoment() {
        let cues = [TranscriptCue(start: 0, end: 60, text: "Cramming feels fluent."),
                    TranscriptCue(start: 60, end: 100, text: "But it fades fast."),
                    TranscriptCue(start: 100, end: 300, text: "Interleaving mixes types.")]
        let episode = Quiz.Episode(title: "E", topics: topics, cues: cues, duration: 300, answers: [:],
                                   ownNotes: [LearnerNote(moment: 70, text: "So fluency isn't learning."),
                                              LearnerNote(moment: 290, text: "  ")])
        let report = Quiz.report([episode])
        #expect(Quiz.contents([episode]) == Quiz.Contents(answers: 0, notes: 1), "empty notes don't count")
        #expect(report.contains("""
        [1:00] Episode: But it fades fast.

        [1:10] Learner's note: So fluency isn't learning.

        [Chapter 2: Blocked vs interleaved]
        """), "a note recorded at 1:10 sits after what was heard by then, with no question before it")
        #expect(report.contains("recorded on my own while listening"))
    }

    @Test func transcriptComesInTimedParagraphs() {
        let cues = (0..<8).map { TranscriptCue(start: Double($0) * 10, end: Double($0) * 10 + 10, text: "c\($0).") }
        #expect(Quiz.timed(cues, from: 0, to: 80)
                == "[0:00] Episode: c0. c1. c2.\n\n[0:30] Episode: c3. c4. c5.\n\n[1:00] Episode: c6. c7.")
        #expect(Quiz.timed(cues, from: 35, to: 55) == "[0:35] Episode: c3. c4. c5.", "starts at the chapter, not before")
    }

    @Test func spokenSkipIsRecognised() {
        #expect(Quiz.isSkip("Skip."))
        #expect(Quiz.isSkip("next one"))
        #expect(Quiz.isSkip("Siguiente"))
        #expect(!Quiz.isSkip("The next step is to mix problem types"))
        #expect(!Quiz.isSkip("El siguiente paso"))
        #expect(!Quiz.isSkip("Next step"))
        #expect(Quiz.isSkip("skip please"))
        #expect(Quiz.isSkip("vale, siguiente"))
        #expect(!Quiz.isSkip(""))
        #expect(!Quiz.isSkip(nil))
    }

    @Test func chimeIsAValidWAV() {
        let wav = Quiz.chimeWAV(sampleRate: 8000)
        #expect(wav.prefix(4) == Data("RIFF".utf8))
        #expect(wav.count == 44 + Int(0.55 * 8000) * 2)
    }
}
