import Foundation
import Testing
@testable import PlayerCore

struct ConnectorUploadTests {
    let chapter = Chapter(relativePath: "Week 1/04 Coding agent the details we skipped.mp3")

    @Test func episodeIDsStartWithTheirPlaylist() {
        let id = Connector.episodeID(playlistID: "pl_abc", chapterID: chapter.id)
        #expect(id == "pl_abc:Week 1/04 Coding agent the details we skipped.mp3")
        #expect(Connector.chapterID(fromEpisodeID: id, playlistID: "pl_abc") == chapter.id)
        #expect(Connector.chapterID(fromEpisodeID: id, playlistID: "pl_other") == nil)
    }

    @Test func newPlaylistIDsAreUnique() {
        let first = Connector.newPlaylistID()
        #expect(first.hasPrefix("pl_"))
        #expect(first != Connector.newPlaylistID())
    }

    @Test func sendsTitleSectionTopicsTranscriptNotesAndBookmarks() throws {
        let notes = [
            VoiceNoteEntry(id: "n1", position: 130, duration: 4, audioPath: "Lectern Notes/n1.m4a",
                           text: "Quiz me on stop conditions", isTranscribing: false),
            VoiceNoteEntry(id: "n2", position: 600, duration: 6, audioPath: "Lectern Notes/n2.m4a",
                           text: "Why a throwaway workspace?", isTranscribing: false),
            VoiceNoteEntry.bookmark(at: 300),
            VoiceNoteEntry(id: "n3", position: 700, duration: 2, audioPath: "Lectern Notes/n3.m4a"),
        ]
        let answers = [QuizSession.Answer(chapterID: chapter.id, topicIndex: 1, noteID: "n2", kind: .notes)]
        let upload = ConnectorEpisodeUpload(
            playlistID: "pl_abc", chapter: chapter, chapterID: chapter.id, duration: 1092,
            topics: [EpisodeMarker(title: "Intro", start: 0), EpisodeMarker(title: "After the end", start: 2000)],
            version: 3, cues: [TranscriptCue(start: 0, end: 41, text: "Welcome back.")],
            notes: notes, answers: answers, playlist: "Agents course")

        #expect(upload.title == "Coding agent the details we skipped")
        #expect(upload.section == "Week 1")
        #expect(upload.chapters == [.init(start: 0, title: "Intro")])
        #expect(upload.chaptersVersion == 3)
        #expect(upload.transcriptStatus == "ready")
        #expect(upload.notes.map(\.kind) == ["note", "bookmark", "answer"])
        #expect(upload.notes[1].seconds == 300)
        #expect(upload.notes[2].prompt == Quiz.notesQuestion)
        // The same text as the in-app "Send to AI", for the connector's study session.
        #expect(upload.recallSession == nil) // n2 is a Lectern-mode note, not a Recall answer
        let session = try #require(upload.notesSession)
        #expect(session.contains("## My study session"))
        #expect(session.contains("Playlist: Agents course"))
        #expect(session.contains("Why a throwaway workspace?"))
        #expect(session.contains("Quiz me on stop conditions"))

        let json = String(bytes: try JSONEncoder().encode(upload), encoding: .utf8) ?? ""
        #expect(json.contains("\"chapters_version\":3"))
        #expect(json.contains("\"transcript_status\":\"ready\""))
        #expect(!json.contains("m4a"))
    }

    @Test func saysWhenTheTranscriptIsMissing() {
        let upload = ConnectorEpisodeUpload(playlistID: "pl_abc", chapter: chapter, chapterID: chapter.id,
                                            duration: 600, topics: [], version: 0, cues: [], notes: [], answers: [])
        #expect(upload.transcriptStatus == "missing")
    }

    @Test func keepsToTheServersLimits() {
        let long = String(repeating: "x", count: 300)
        let topics = (0..<250).map { EpisodeMarker(title: $0 == 0 ? long : "T\($0)", start: Double($0)) }
        let upload = ConnectorEpisodeUpload(playlistID: "p", chapter: chapter, chapterID: chapter.id,
                                            duration: 1000, topics: topics, version: 0, cues: [], notes: [], answers: [])
        #expect(upload.chapters.count == Connector.maxTopics)
        #expect(upload.chapters[0].title.count == Connector.maxTopicTitle)
        let episodes = (0..<60).map { _ in upload }
        #expect(ConnectorPlaylistUpload(name: "P", episodes: episodes).episodes.count == Connector.maxEpisodesPerPlaylist)
    }

    @Test func decodesTheServersChanges() throws {
        let json = """
        {"episode_id":"pl_abc:a.mp3","playlist_id":"pl_abc","base_version":0,"version":1,
         "chapters":[{"start":0,"title":"Why go back"},{"start":118,"title":"When to stop"}]}
        """
        let change = try JSONDecoder().decode(ConnectorChange.self, from: Data(json.utf8))
        #expect(change.markers == [EpisodeMarker(title: "Why go back", start: 0),
                                   EpisodeMarker(title: "When to stop", start: 118)])
    }
}

struct ConnectorRenameTests {
    let chapter = Chapter(relativePath: "Week 1/04 rec_0412.mp3")

    @Test func aGivenNameIsShownAndTheFileTitleKept() {
        #expect(chapter.displayTitle == "rec_0412")
        let named = chapter.named("  Sandboxes and budgets ")
        #expect(named.displayTitle == "Sandboxes and budgets")
        #expect(named.fileTitle == "rec_0412")
        #expect(named.id == chapter.id)
        #expect(named.named("").displayTitle == "rec_0412")
        #expect(chapter.named(nil).customTitle == nil)
    }

    @Test func sendsTheFileTitleOnlyForARenamedEpisode() throws {
        let plain = ConnectorEpisodeUpload(playlistID: "p", chapter: chapter, chapterID: chapter.id,
                                           duration: 60, topics: [], version: 0, cues: [], notes: [], answers: [])
        #expect(plain.fileTitle == nil)
        #expect(!(String(bytes: try JSONEncoder().encode(plain), encoding: .utf8) ?? "").contains("file_title"))
        let named = ConnectorEpisodeUpload(playlistID: "p", chapter: chapter.named("Sandboxes"), chapterID: chapter.id,
                                           duration: 60, topics: [], version: 0, cues: [], notes: [], answers: [])
        #expect(named.title == "Sandboxes")
        #expect(named.fileTitle == "rec_0412")
    }

    @Test func decodesTheServersRenames() throws {
        let json = """
        [{"change_id":"c1","kind":"episode","playlist_id":"p","episode_id":"p:a.mp3","name":"Sandboxes"},
         {"change_id":"c2","kind":"playlist","playlist_id":"p","name":"Agents"}]
        """
        let renames = try JSONDecoder().decode([ConnectorRename].self, from: Data(json.utf8))
        #expect(renames == [
            ConnectorRename(changeID: "c1", kind: .episode, playlistID: "p", episodeID: "p:a.mp3", name: "Sandboxes"),
            ConnectorRename(changeID: "c2", kind: .playlist, playlistID: "p", episodeID: nil, name: "Agents"),
        ])
    }
}

struct ConnectorEditTests {
    @Test func reorderPutsTheWantedFirstAndKeepsTheRest() {
        #expect(ConnectorEdit.reordered(["a", "b", "c", "d"], wanted: ["c", "a"]) == ["c", "a", "b", "d"])
        #expect(ConnectorEdit.reordered(["a", "b"], wanted: ["x", "b", "b"]) == ["b", "a"])
    }

    @Test func decodesTheServersEditsAndSkipsUnknownKinds() throws {
        let json = """
        [{"change_id":"c1","kind":"playlist_order","playlist_ids":["p2","p1"]},
         {"change_id":"c2","kind":"episode_order","playlist_id":"p1","episode_ids":["p1:b.mp3"]},
         {"change_id":"c3","kind":"artwork","playlist_id":"p1","artwork":"number-3"},
         {"change_id":"c4","kind":"something_new","playlist_id":"p1"}]
        """
        let edits = try JSONDecoder().decode([ConnectorEdit].self, from: Data(json.utf8))
        #expect(edits.map(\.kind) == [.playlistOrder, .episodeOrder, .artwork, .unknown])
        #expect(edits[0].playlistIDs == ["p2", "p1"])
        #expect(edits[1].episodeIDs == ["p1:b.mp3"])
        #expect(edits[2].artwork == "number-3")
    }

    @Test func sendsTheLibraryPlaceAndArtwork() throws {
        let upload = ConnectorPlaylistUpload(name: "P", episodes: [], position: 2, artwork: "number-3")
        let json = String(bytes: try JSONEncoder().encode(upload), encoding: .utf8) ?? ""
        #expect(json.contains("\"position\":2"))
        #expect(json.contains("\"artwork\":\"number-3\""))
    }
}

struct ConnectorVersionBookTests {
    let intro = [EpisodeMarker(title: "Intro", start: 0)]
    let mine = [EpisodeMarker(title: "Mine", start: 0)]

    func change(base: Int, version: Int, title: String = "From Claude") -> ConnectorChange {
        ConnectorChange(episodeID: "p:a.mp3", playlistID: "p", baseVersion: base, version: version,
                        chapters: [.init(start: 0, title: title)])
    }

    @Test func versionGoesUpOnlyWhenTopicsChangeOnTheiPhone() {
        var book = ConnectorVersionBook()
        #expect(book.version(for: "p:a.mp3", topics: []) == 0)
        #expect(book.version(for: "p:a.mp3", topics: []) == 0)
        #expect(book.version(for: "p:a.mp3", topics: intro) == 1)
        #expect(book.version(for: "p:a.mp3", topics: intro) == 1)
    }

    @Test func appliesAnAIChangeMadeOnWhatItRead() {
        var book = ConnectorVersionBook()
        _ = book.version(for: "p:a.mp3", topics: [])
        let claude = change(base: 0, version: 1)
        #expect(book.decision(for: claude, currentTopics: []) == .apply)
        book.applied(claude)
        #expect(book.decision(for: claude, currentTopics: claude.markers) == .alreadyApplied)
        #expect(book.version(for: "p:a.mp3", topics: claude.markers) == 1)
    }

    @Test func keepsTopicsThePersonChangedAfterTheAIRead() {
        var book = ConnectorVersionBook()
        _ = book.version(for: "p:a.mp3", topics: [])
        #expect(book.decision(for: change(base: 0, version: 1), currentTopics: mine) == .keepLocal)
    }

    @Test func refusesAChangeMadeOnAnOlderVersion() {
        var book = ConnectorVersionBook()
        _ = book.version(for: "p:a.mp3", topics: [])
        _ = book.version(for: "p:a.mp3", topics: mine)
        #expect(book.decision(for: change(base: 0, version: 1), currentTopics: mine) == .keepLocal)
    }

    @Test func forgetsAPlaylistThatStopsBeingShared() {
        var book = ConnectorVersionBook()
        _ = book.version(for: "p:a.mp3", topics: [])
        _ = book.version(for: "q:b.mp3", topics: [])
        book.forget(playlistID: "p")
        #expect(book.entries.keys.sorted() == ["q:b.mp3"])
    }
}
