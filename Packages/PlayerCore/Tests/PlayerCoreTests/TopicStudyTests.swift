import Foundation
import Testing
@testable import PlayerCore

struct TopicStudyTests {
    @Test func keysUseChapterAndWholeSeconds() {
        #expect(TopicStudy.key(chapterID: "Part 1/a.mp3", topic: EpisodeMarker(title: "X", start: 99.4)) == "Part 1/a.mp3#99")
    }

    @Test func draggingLandsWhereTheFingerIs() {
        let pieces: [TimeInterval] = [0, 100, 250]
        #expect(TopicStudy.dragTarget(140, pieceStarts: pieces, tolerance: 3) == 140)
        #expect(TopicStudy.dragTarget(230, pieceStarts: pieces, tolerance: 3) == 230)
    }

    @Test func draggingNearAChapterStartSticksToIt() {
        let pieces: [TimeInterval] = [0, 100, 250]
        #expect(TopicStudy.dragTarget(102, pieceStarts: pieces, tolerance: 3) == 100)
        #expect(TopicStudy.dragTarget(248, pieceStarts: pieces, tolerance: 3) == 250)
        #expect(TopicStudy.dragTarget(1, pieceStarts: pieces, tolerance: 3) == 0)
    }

    @Test func longEpisodesStillAllowFineScrubbing() {
        let starts: [TimeInterval] = [0, 900, 1800]
        #expect(TopicStudy.dragTarget(940, pieceStarts: starts, tolerance: 96) == 940)
        #expect(TopicStudy.dragTarget(903, pieceStarts: starts, tolerance: 96) == 900)
    }

    @Test func noChaptersMeansNoSticking() {
        #expect(TopicStudy.dragTarget(42, pieceStarts: [], tolerance: 3) == 42)
    }
}
