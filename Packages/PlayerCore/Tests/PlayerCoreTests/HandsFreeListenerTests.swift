import Foundation
import Testing
@testable import PlayerCore

struct HandsFreeListenerTests {
    /// Runs the listener every 0.2 s, as the app does, until it ends. Returns how and when.
    private func run(_ timing: HandsFreeListener.Timing = .answer,
                     voice: (TimeInterval) -> Bool,
                     words: (TimeInterval) -> String? = { _ in nil }) -> (end: HandsFreeListener.End, at: TimeInterval)? {
        var listener = HandsFreeListener(timing: timing)
        for tick in 1...2_000 {
            let time = Double(tick) * 0.2
            if let end = listener.hear(at: time, level: voice(time) ? -20 : -60, words: words(time)) {
                return (end, time)
            }
        }
        return nil
    }

    @Test func savesAfterThreeSecondsOfQuiet() {
        let result = run(voice: { $0 < 3 })
        #expect(result?.end == .spoke)
        #expect(result.map { $0.at >= 5.8 && $0.at <= 6.2 } == true, "3 s of speech, then 3 s of quiet")
    }

    @Test func aThinkingPauseDoesNotEndTheAnswer() {
        // Speaks, thinks for 2.4 s, speaks again.
        let result = run(voice: { ($0 < 2) || ($0 > 4.2 && $0 < 7) })
        #expect(result?.end == .spoke)
        #expect((result?.at ?? 0) > 9.5)
    }

    @Test func skipsAfterFiveSecondsWithNothingSaid() {
        #expect(run(voice: { _ in false }).map { $0.end == .nothingSaid && $0.at >= 4.8 && $0.at <= 5.2 } == true)
        // Starting after 4 s is still in time.
        #expect(run(voice: { $0 > 4 && $0 < 6 })?.end == .spoke)
    }

    @Test func aSpokenSkipActsAtOnce() {
        let result = run(voice: { $0 > 1 && $0 < 1.6 }, words: { $0 > 1.6 ? "Skip." : nil })
        #expect(result?.end == .skip)
        #expect((result?.at ?? 99) < 3, "within a second of the word, not after the 5 s wait")
    }

    @Test func skipIsHeardEvenWhenTheMicIsQuiet() {
        // AirPods can measure below the voice level; the recognised word still counts.
        let result = run(voice: { _ in false }, words: { $0 > 1.4 ? "next" : nil })
        #expect(result?.end == .skip)
    }

    @Test func nextAtTheStartOfASentenceIsNotASkip() {
        // "Next…" recognised first, then the rest of the sentence keeps coming.
        let result = run(voice: { $0 < 6 }, words: { time in
            time < 0.6 ? nil : time < 1.4 ? "Next" : "Next step is to mix problem types"
        })
        #expect(result?.end == .spoke)
    }

    @Test func recognisedWordsKeepTheRecordingOpen() {
        // The level never crosses the threshold, but words keep arriving until 7 s.
        let result = run(voice: { _ in false }, words: { time in
            String(repeating: "word ", count: Int(min(time, 7)))
        })
        #expect(result?.end == .spoke)
        #expect((result?.at ?? 0) >= 9.8)
    }

    @Test func stopsAtTheLongestRecording() {
        // Speech dips between words; a level that never dips is the room, not a voice.
        let result = run(HandsFreeListener.Timing(quiet: 3, longest: 30), voice: { Int(($0 * 5).rounded()) % 2 == 0 })
        #expect(result.map { $0.end == .spoke && $0.at >= 30 && $0.at < 30.3 } == true)
    }
}

struct HandsFreeNoiseAndSaveTests {
    /// Every 0.2 s with the given level and words, until it ends.
    private func run(level: (TimeInterval) -> Float,
                     words: (TimeInterval) -> String? = { _ in nil }) -> (end: HandsFreeListener.End, at: TimeInterval)? {
        var listener = HandsFreeListener(timing: .note)
        for tick in 1...2_000 {
            let time = Double(tick) * 0.2
            if let end = listener.hear(at: time, level: level(time), words: words(time)) { return (end, time) }
        }
        return nil
    }

    @Test func aNoisyRoomStillEndsAfterThreeSecondsOfQuiet() {
        // A fan at −32 dBFS (above the old fixed −38 that counted as voice), speech at −15 for 3 s.
        let result = run(level: { $0 > 1 && $0 < 4 ? -15 : -32 })
        #expect(result?.end == .spoke)
        #expect(result.map { $0.at >= 6.6 && $0.at <= 7.2 } == true, "3 s after the voice stops, not never")
    }

    @Test func noiseAloneIsNotSpeech() {
        let result = run(level: { Int($0 * 5) % 2 == 0 ? -30 : -33 })
        #expect(result?.end == .nothingSaid)
    }

    @Test func sayingSaveEndsTheNoteAtOnce() {
        // Speaking, then "save": no 5 s wait.
        let ended = run(level: { $0 > 1 && $0 < 6.2 ? -15 : -40 }, words: { time in
            time < 6 ? "I want more examples of spacing" : "I want more examples of spacing. Save."
        })
        #expect(ended?.end == .save)
        #expect((ended?.at ?? 99) < 7.5)
    }

    @Test func tryAgainRecordsAgain() {
        #expect(Quiz.endsWithRetry("No, that was wrong. Try again."))
        #expect(Quiz.endsWithRetry("otra vez"))
        #expect(Quiz.endsWithRetry("Again."))
        #expect(Quiz.endsWithRetry("Let me try it again"))
        #expect(!Quiz.endsWithRetry("we see this again"))
        #expect(Quiz.endsWithRetry("repetir"))
        #expect(!Quiz.endsWithRetry("Try again later with more examples"))
        let result = run(level: { $0 > 1 && $0 < 3 ? -15 : -40 }, words: { $0 > 2 ? "Hmm no. Try again." : nil })
        #expect(result?.end == .retry)
    }

    @Test func aCommandHeardByEitherLanguageCounts() {
        // The Spanish recogniser makes "esquí" of an English "skip"; the English one hears it right.
        var listener = HandsFreeListener(timing: .note)
        var end: HandsFreeListener.End?
        for tick in 1...20 where end == nil {
            let time = Double(tick) * 0.2
            let heard = time > 1 ? ["Esquí.", "Skip."] : []
            end = listener.hear(at: time, level: time > 0.6 && time < 1.2 ? -15 : -40, transcripts: heard)
        }
        #expect(end == .skip)
        #expect(HandsFreeListener.command(in: ["Bueno, eso es todo. Listo.", "Well that's it"]) == .save)
        #expect(HandsFreeListener.command(in: ["Otra vez", "Other ways"]) == .retry)
        #expect(HandsFreeListener.command(in: ["The next step is mixing", "El siguiente paso"]) == nil)
    }

    @Test func liveBackupSurvivesReopeningAndFileFailure() {
        let live = ["Spacing improves recall. Save."]
        let backup = Quiz.noteTranscript(file: nil, live: live, handsFree: true)
        #expect(backup == "Spacing improves recall.")
        let entry = VoiceNoteEntry(position: 5, duration: 4, audioPath: "Lectern Notes/take.m4a", text: backup)
        let document = NotesDocument.appending(entry, to: nil, chapterTitle: "Study")
        let reopened = NotesDocument.parse(document).first
        #expect(reopened?.text == backup)
        #expect(reopened?.audioPath == entry.audioPath)
        #expect(Quiz.noteTranscript(file: "Save.", live: live, handsFree: true) == backup)
        #expect(Quiz.noteTranscript(file: "  ", live: live, handsFree: true) == backup)
        #expect(Quiz.noteTranscript(file: "Complete note. Done.", live: live, handsFree: true) == "Complete note.")
        #expect(Quiz.noteTranscript(file: "Done.", live: [], handsFree: false) == "Done.")
    }

    @Test func consecutiveVoiceNotesKeepTheirOwnBackupAndAudio() {
        let phrases = ["First thought. Save.", "Second thought. Save.", "Third thought. Done."]
        var document: String?
        for (index, phrase) in phrases.enumerated() {
            let backup = Quiz.noteTranscript(file: nil, live: [phrase], handsFree: true)
            let entry = VoiceNoteEntry(id: "note-\(index)", position: Double(index), duration: 4,
                                       audioPath: "Lectern Notes/\(index).m4a", text: backup)
            document = NotesDocument.appending(entry, to: document, chapterTitle: "Study")
        }
        let notes = NotesDocument.parse(document ?? "")
        #expect(notes.map(\.text) == ["First thought.", "Second thought.", "Third thought."])
        #expect(notes.map(\.audioPath) == (0..<3).map { "Lectern Notes/\($0).m4a" })
        let updated = NotesDocument.settingText("Second thought corrected.", forNoteID: "note-1", in: document ?? "")
        #expect(NotesDocument.parse(updated).map(\.text) == ["First thought.", "Second thought corrected.", "Third thought."])
    }

    @Test func quietSpeechCanChangeWithoutGettingLonger() {
        var listener = HandsFreeListener(timing: .note)
        #expect(listener.hear(at: 1, level: -65, words: "cat") == nil)
        #expect(listener.hear(at: 3, level: -65, words: "dog") == nil)
        #expect(listener.hear(at: 4, level: -65, words: "dog") == nil)
        #expect(listener.hear(at: 6, level: -65, words: "dog") == .spoke)
    }

    @Test func retryIsACommandAtTheEndOnly() {
        #expect(HandsFreeListener.command(in: ["Wrong answer. Retry."]) == .retry)
        #expect(HandsFreeListener.command(in: ["Retry the exercise tomorrow"]) == nil)
    }

    @Test func saveIsTakenOffTheNote() {
        #expect(Quiz.endsWithSave("Quiz me on this tomorrow. Save."))
        #expect(Quiz.endsWithSave("vale, guardar"))
        #expect(!Quiz.endsWithSave("Save this for later please"))
        #expect(Quiz.withoutSaveCommand("Quiz me on this tomorrow. Save.") == "Quiz me on this tomorrow.")
        #expect(Quiz.withoutSaveCommand("More examples, done") == "More examples")
        #expect(Quiz.withoutSaveCommand("Done.") == nil)
        #expect(Quiz.withoutSaveCommand("No command here") == "No command here")
        #expect(Quiz.withoutSaveCommand(nil) == nil)
    }
}

struct SpokenControlTests {
    @Test func bothModesRecognizeCommandsAfterDictation() {
        for timing in [HandsFreeListener.Timing.answer, .note] {
            for (phrase, expected) in [("Skip", HandsFreeListener.End.skip), ("Retry!", .retry),
                                       ("Re-try", .retry), ("Save.", .save), ("Try again", .retry)] {
                var listener = HandsFreeListener(timing: timing)
                let words = "Please explain the heart valves. " + phrase
                #expect(listener.hear(at: 1, level: -48, transcripts: [words]) == nil)
                #expect(listener.hear(at: 1.5, level: -48, transcripts: [words]) == nil)
                #expect(listener.hear(at: 2, level: -48, transcripts: [words]) == expected)
            }
        }
    }

    @Test func preserveStudyContent() {
        #expect(!Quiz.endsWithSkip("Skip this chapter tomorrow"))
        #expect(!Quiz.endsWithRetry("Retry the exercise later"))
        #expect(Quiz.withoutSaveCommand("Review chapter 42, save") == "Review chapter 42")
    }
}

