import Foundation

/// All of a playlist's voice notes as one Markdown file, written to be pasted into an AI chat:
/// a short header says what the notes are, then the notes grouped by episode in playlist order,
/// each with the time in the episode and when it was recorded.
public enum NotesExport {
    public static func markdown(playlist: String, chapters: [Chapter], notes: [(chapterID: String, entry: VoiceNoteEntry)],
                                exportedAt: Date = .now, timeZone: TimeZone = .current) -> String {
        let byChapter = Dictionary(grouping: notes, by: \.chapterID)
        let episodes = chapters.filter { byChapter[$0.id] != nil }

        var text = """
        # Listening notes: \(playlist)

        These are voice notes I recorded while listening to the audio episodes in "\(playlist)". \
        They are grouped by episode, in playlist order. Each note starts with the time in the episode \
        where I paused to record it and when I recorded it, followed by what I said. \
        Please use them to answer my questions and to explain or expand on those moments of the episodes.

        Exported \(stamp(exportedAt, timeZone)). \(count(notes.count, "note")) across \(count(episodes.count, "episode")).

        """
        for chapter in episodes {
            let title = [chapter.sectionTitle, chapter.displayTitle].compactMap { $0 }.joined(separator: " / ")
            text += "\n## \(title)\nFile: \(chapter.relativePath)\n"
            for note in byChapter[chapter.id, default: []].map(\.entry).sorted(by: { $0.position < $1.position }) {
                text += "\n### At \(NotesDocument.clock(note.position)) · recorded \(stamp(note.createdAt, timeZone))\n"
                text += body(of: note) + "\n"
            }
        }
        return text + "\n---\n_\(ShareCredit.line)_\n"
    }

    private static func body(of note: VoiceNoteEntry) -> String {
        if let text = note.text, !text.isEmpty { return text }
        if note.isBookmark { return "_(bookmark: I marked this moment)_" }
        return note.isTranscribing ? "_(still being transcribed)_" : "_(voice note without a transcript)_"
    }

    private static func count(_ number: Int, _ noun: String) -> String {
        "\(number) \(noun)\(number == 1 ? "" : "s")"
    }

    /// "2026-12-15 09:31", unambiguous in any language.
    private static func stamp(_ date: Date, _ timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }
}
