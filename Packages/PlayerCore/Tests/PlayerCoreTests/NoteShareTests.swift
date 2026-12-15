import Testing
@testable import PlayerCore

struct NoteShareTests {
    @Test func givesTheAIThePassageAndTheNote() {
        let message = NoteShare.message(note: " Why does spacing help? ", episodeTitle: "Memory",
                                        playlistName: "Study", position: 754, passage: "Review just before you forget.")
        #expect(message.hasPrefix("I'm studying “Memory” from “Study”. At \(NotesDocument.clock(754)) I paused"))
        #expect(message.contains("What was said just before:\n“Review just before you forget.”"))
        #expect(message.contains("My note:\nWhy does spacing help?"))
        #expect(message.hasSuffix("Shared with Lectern"))
    }

    @Test func pointsToTheRecordingWithoutATranscript() {
        let message = NoteShare.message(note: nil, episodeTitle: "Memory", playlistName: "Study",
                                        position: 5, passage: nil)
        #expect(message.contains("My note is in the attached recording."))
        #expect(!message.contains("What was said"))
    }
}
