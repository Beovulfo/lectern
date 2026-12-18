import Foundation
import Observation
import PlayerCore

/// The open playlist's voice notes. They live in the playlist folder itself, so they travel
/// with it through iCloud Drive: one `Episode.notes.md` per episode, recordings in "Lectern Notes".
/// In a combined playlist each note stays in its own episode's folder.
@MainActor
@Observable
final class NotesStore {
    struct Note: Identifiable {
        let chapterID: String
        let chapterTitle: String
        var entry: VoiceNoteEntry
        var id: String { entry.id }
    }

    /// Newest first, across every episode in the playlist.
    private(set) var notes: [Note] = []

    @ObservationIgnored private var folders: PlaylistFolders?
    @ObservationIgnored private var chapters: [Chapter] = []

    @ObservationIgnored private var active = Set<String>()
    @ObservationIgnored private var transcriptionTail: Task<Void, Never>?

    /// Reads every episode's notes file in the playlist's folders.
    func load(folders: PlaylistFolders, chapters: [Chapter]) {
        self.folders = folders
        self.chapters = chapters
        var loaded: [Note] = []
        for chapter in chapters {
            guard let url = notesURL(forChapterID: chapter.id), let text = read(url) else { continue }
            loaded += NotesDocument.parse(text).map {
                Note(chapterID: chapter.id, chapterTitle: chapter.displayTitle, entry: $0)
            }
        }
        notes = loaded.sorted { $0.entry.createdAt > $1.entry.createdAt }
        for note in notes where note.entry.isTranscribing && !note.entry.isBookmark {
            transcribe(note)
        }
    }

    /// Saves a new recording next to its episode, then transcribes it on the device.
    @discardableResult
    func add(recordingAt tempURL: URL, duration: TimeInterval, chapter: Chapter, position: TimeInterval,
             handsFree: Bool = false, liveWords: [String] = []) throws -> Note? {
        guard let folder = folders?.location(ofChapterID: chapter.id)?.folder else { return nil }
        let id = UUID().uuidString
        let audioPath = "\(NotesDocument.audioFolder)/\(id).m4a"
        let audioURL = folder.appending(path: audioPath)
        try FileManager.default.createDirectory(at: audioURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: tempURL, to: audioURL)

        let backup = Quiz.noteTranscript(file: nil, live: liveWords, handsFree: handsFree)
        let entry = VoiceNoteEntry(id: id, position: position, duration: duration, audioPath: audioPath, text: backup)
        try updateFile(forChapterPath: chapter.id) {
            NotesDocument.appending(entry, to: $0, chapterTitle: chapter.title)
        }
        let note = Note(chapterID: chapter.id, chapterTitle: chapter.displayTitle, entry: entry)
        notes.insert(note, at: 0)

        transcribe(note, handsFree: handsFree)
        return note
    }

    /// Reuse the saved audio for interrupted work and user-initiated retries.
    func transcribe(_ note: Note, handsFree: Bool = false) {
        guard let url = audioURL(for: note), let index = notes.firstIndex(where: { $0.id == note.id }),
              active.insert(note.id).inserted else { return }
        notes[index].entry.isTranscribing = true
        let previous = transcriptionTail
        transcriptionTail = Task {
            // File recognition shares speech resources. Do not start multiple notes at once.
            await previous?.value
            defer { active.remove(note.id) }
            let transcript = if let fake = UITestSupport.fakeTranscript { fake } else {
                await NoteTranscriber.transcribe(fileAt: url)
            }
            guard let current = notes.firstIndex(where: { $0.id == note.id }),
                  audioURL(for: notes[current]) == url else { return }
            // Only a live Skip discards a take. Never delete saved audio based on a later guess.
            let text = Quiz.noteTranscript(file: transcript, live: [], handsFree: handsFree) ?? notes[current].entry.text
            do {
                try updateFile(forChapterPath: note.chapterID) { existing in
                    guard let existing else { return "" }
                    return NotesDocument.settingText(text, forNoteID: note.id, in: existing)
                }
                notes[current].entry.text = text
            } catch {
                // Keep the original text and allow another attempt from Notes.
            }
            notes[current].entry.isTranscribing = false
        }
    }

    /// Marks the moment in the episode's notes file, without pausing or recording.
    func addBookmark(chapter: Chapter, position: TimeInterval) throws {
        let entry = VoiceNoteEntry.bookmark(at: position)
        try updateFile(forChapterPath: chapter.id) {
            NotesDocument.appending(entry, to: $0, chapterTitle: chapter.title)
        }
        notes.insert(Note(chapterID: chapter.id, chapterTitle: chapter.displayTitle, entry: entry), at: 0)
    }

    /// Removes a note from its episode's file and deletes its recording. Other notes stay.
    func delete(_ note: Note) {
        try? updateFile(forChapterPath: note.chapterID) {
            NotesDocument.removing(noteID: note.id, from: $0 ?? "")
        }
        if let url = audioURL(for: note) { try? FileManager.default.removeItem(at: url) }
        notes.removeAll { $0.id == note.id }
    }

    /// Every note as one Markdown document for sharing, grouped by episode in playlist order.
    func exportMarkdown(playlist: String) -> String {
        NotesExport.markdown(playlist: playlist, chapters: chapters,
                             notes: notes.map { ($0.chapterID, $0.entry) })
    }

    /// A recording's path is relative to the folder its episode is in.
    func audioURL(for note: Note) -> URL? {
        guard !note.entry.isBookmark, let folder = folders?.location(ofChapterID: note.chapterID)?.folder else { return nil }
        return folder.appending(path: note.entry.audioPath)
    }

    /// "Episode.notes.md" next to the episode, in whichever of the playlist's folders it is.
    private func notesURL(forChapterID id: String) -> URL? {
        folders?.location(ofChapterID: id).map { $0.folder.appending(path: NotesDocument.path(forChapterPath: $0.path)) }
    }

    // MARK: Files

    private func read(_ url: URL) -> String? {
        var result: String?
        var error: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &error) { readURL in
            result = try? String(contentsOf: readURL, encoding: .utf8)
        }
        return result
    }

    /// Reads, transforms and writes an episode's notes file in one coordinated step, so iCloud sees one change.
    private func updateFile(forChapterPath chapterPath: String, _ transform: (String?) -> String) throws {
        guard let url = notesURL(forChapterID: chapterPath) else { return }
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forMerging, error: &coordinationError) { writeURL in
            do {
                let existing = FileManager.default.fileExists(atPath: writeURL.path)
                    ? try String(contentsOf: writeURL, encoding: .utf8) : nil
                try transform(existing).write(to: writeURL, atomically: true, encoding: .utf8)
            } catch {
                writeError = error
            }
        }
        if let error = coordinationError ?? writeError { throw error }
    }
}

