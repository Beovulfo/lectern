import Foundation
import Testing
@testable import PlayerCore

@Suite("Voice notes file")
struct NotesDocumentTests {
    private let date = Date(timeIntervalSince1970: 1_797_000_000)

    private func entry(_ id: String, at position: TimeInterval, text: String? = nil,
                       transcribing: Bool = true) -> VoiceNoteEntry {
        VoiceNoteEntry(id: id, createdAt: date, position: position, duration: 5,
                       audioPath: "Lectern Notes/\(id).m4a", text: text, isTranscribing: transcribing)
    }

    @Test func sidecarSitsNextToTheEpisode() {
        #expect(NotesDocument.path(forChapterPath: "Part 1/03 Memory.mp3") == "Part 1/03 Memory.notes.md")
    }

    @Test func notesAccumulateAcrossSessions() {
        let first = NotesDocument.appending(entry("a", at: 754, text: "First thought", transcribing: false),
                                            to: nil, chapterTitle: "03 Memory")
        let second = NotesDocument.appending(entry("b", at: 30), to: first, chapterTitle: "03 Memory")

        #expect(second.hasPrefix("# Notes: 03 Memory\n"))
        #expect(second.contains("· at 12:34"))
        let notes = NotesDocument.parse(second)
        #expect(notes.map(\.id) == ["a", "b"])
        #expect(notes[0].text == "First thought")
        #expect(notes[0].createdAt == date)
        #expect(notes[1].isTranscribing)
        #expect(notes[1].text == nil)
    }

    @Test func transcriptFillsInOnlyItsOwnNote() {
        var doc = NotesDocument.appending(entry("a", at: 1), to: nil, chapterTitle: "Intro")
        doc = NotesDocument.appending(entry("b", at: 2), to: doc, chapterTitle: "Intro")
        doc = NotesDocument.settingText("Check the second study", forNoteID: "b", in: doc)

        let notes = NotesDocument.parse(doc)
        #expect(notes[0].isTranscribing)
        #expect(notes[1].text == "Check the second study")
        #expect(!notes[1].isTranscribing)
        #expect(doc.hasPrefix("# Notes: Intro\n\n## "))
    }

    @Test func failedTranscriptKeepsTheVoiceNote() {
        var doc = NotesDocument.appending(entry("a", at: 1), to: nil, chapterTitle: "Intro")
        doc = NotesDocument.settingText(nil, forNoteID: "a", in: doc)
        let note = NotesDocument.parse(doc)[0]
        #expect(note.text == nil)
        #expect(!note.isTranscribing)
    }

    @Test func removingKeepsOtherNotesAndHandwrittenText() {
        var doc = NotesDocument.appending(entry("a", at: 1, text: "Keep", transcribing: false),
                                          to: "# Notes: Intro\nMy own line\n", chapterTitle: "Intro")
        doc = NotesDocument.appending(entry("b", at: 2, text: "Drop", transcribing: false),
                                      to: doc, chapterTitle: "Intro")
        doc = NotesDocument.removing(noteID: "b", from: doc)
        #expect(NotesDocument.parse(doc).map(\.id) == ["a"])
        #expect(doc.contains("My own line"))
    }

    @Test func multiLineTranscriptRoundTrips() {
        let doc = NotesDocument.appending(entry("a", at: 1, text: "Line one\nLine two", transcribing: false),
                                          to: nil, chapterTitle: "Intro")
        #expect(NotesDocument.parse(doc)[0].text == "Line one\nLine two")
    }

    @Test func clockFormats() {
        #expect(NotesDocument.clock(754.9) == "12:34")
        #expect(NotesDocument.clock(3725) == "1:02:05")
    }

    @Test func recordingsAreNotChapters() {
        let chapters = ChapterList.make(fromRelativePaths: ["01.mp3", "Lectern Notes/x.m4a", "01.notes.md"])
        #expect(chapters.map(\.id) == ["01.mp3"])
    }

    /// A parent folder added later: each course's own "Lectern Notes" is a level down.
    @Test func recordingsInASubfolderAreNotChapters() {
        let chapters = ChapterList.make(fromRelativePaths: ["Biology/01.mp3", "Biology/Lectern Notes/x.m4a"])
        #expect(chapters.map(\.id) == ["Biology/01.mp3"])
    }

    @Test func bookmarksRoundTripWithoutARecording() {
        let mark = VoiceNoteEntry.bookmark(at: 90, createdAt: date)
        let file = NotesDocument.appending(mark, to: nil, chapterTitle: "01 Intro")
        #expect(file.contains("_Bookmark._"))
        let parsed = NotesDocument.parse(file)
        #expect(parsed == [mark])
        #expect(parsed.first?.isBookmark == true)
    }
}
