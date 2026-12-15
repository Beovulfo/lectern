import Foundation
import Testing
@testable import PlayerCore

struct ClipTranscriptTests {
    private let cues = [
        TranscriptCue(start: 0, end: 10, text: "Intro."),
        TranscriptCue(start: 10, end: 20, text: "Cells have walls."),
        TranscriptCue(start: 20, end: 30, text: "Mitochondria make energy."),
        TranscriptCue(start: 30, end: 40, text: "Outro.")
    ]

    @Test func picksOverlappingCues() {
        let range = ClipRange(endingAt: 28, episodeLength: 40)
        #expect(ClipTranscript.text(of: cues, in: range) == "Intro. Cells have walls. Mitochondria make energy.")
        let later = ClipRange(endingAt: 40, episodeLength: 40)
        #expect(ClipTranscript.text(of: cues, in: later) == "Cells have walls. Mitochondria make energy. Outro.")
    }

    @Test func sidecarsPreferVTT() {
        let urls = ClipTranscript.sidecarURLs(forEpisodeAt: URL(filePath: "/x/01 Cells.mp3"))
        #expect(urls.map(\.lastPathComponent) == ["01 Cells.vtt", "01 Cells.srt"])
    }

    @Test func messageJoinsNoteQuoteAndSource() {
        let range = ClipRange(endingAt: 780, episodeLength: 5000)
        let message = ClipTranscript.message(note: " Look! ", transcript: "Cells.", episodeTitle: "Week 3", range: range)
        #expect(message == "Look!\n\n“Cells.”\n\n— Week 3, 12:30\n\nShared with Lectern")
        let bare = ClipTranscript.message(note: "", transcript: nil, episodeTitle: "Week 3", range: range)
        #expect(bare == "— Week 3, 12:30\n\nShared with Lectern")
    }
}
