import Foundation
import Testing
@testable import PlayerCore

@Suite("Notes export")
struct NotesExportTests {
    @Test func groupsByEpisodeInPlaylistOrderWithMetadata() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        let date = Date(timeIntervalSince1970: 1_797_000_000)  // 2026-12-11 14:40 UTC
        let chapters = ["01 Welcome.mp3", "Part 1/01 Recall.mp3", "Part 1/02 Review.mp3"].map(Chapter.init(relativePath:))
        func note(_ id: String, _ position: TimeInterval, _ text: String?) -> VoiceNoteEntry {
            VoiceNoteEntry(id: id, createdAt: date, position: position, duration: 4,
                           audioPath: "Lectern Notes/\(id).m4a", text: text, isTranscribing: false)
        }
        let markdown = NotesExport.markdown(
            playlist: "Biology",
            chapters: chapters,
            notes: [("Part 1/01 Recall.mp3", note("b", 754, "Why spacing works?")),
                    ("01 Welcome.mp3", note("a", 5, nil)),
                    ("Part 1/01 Recall.mp3", note("c", 30, "Define recall."))],
            exportedAt: date, timeZone: utc
        )

        #expect(markdown.hasPrefix("# Listening notes: Biology\n"))
        #expect(markdown.contains("Exported 2026-12-11 14:40. 3 notes across 2 episodes."))
        #expect(markdown.hasSuffix("\n---\n_Shared with Lectern_\n"))
        #expect(!markdown.contains("Review"))  // episodes without notes are left out
        let welcome = try #require(markdown.range(of: "## Welcome\nFile: 01 Welcome.mp3"))
        let recall = try #require(markdown.range(of: "## Part 1 / Recall\nFile: Part 1/01 Recall.mp3"))
        #expect(welcome.lowerBound < recall.lowerBound)
        #expect(markdown.contains("### At 0:05 · recorded 2026-12-11 14:40\n_(voice note without a transcript)_"))
        let early = try #require(markdown.range(of: "### At 0:30"))
        let late = try #require(markdown.range(of: "### At 12:34 · recorded 2026-12-11 14:40\nWhy spacing works?"))
        #expect(early.lowerBound < late.lowerBound)
    }
}
