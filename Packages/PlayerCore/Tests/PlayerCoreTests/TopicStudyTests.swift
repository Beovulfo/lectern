import Foundation
import Testing
@testable import PlayerCore

struct TopicStudyTests {
    @Test func keysUseChapterAndWholeSeconds() {
        #expect(TopicStudy.key(chapterID: "Part 1/a.mp3", topic: EpisodeMarker(title: "X", start: 99.4)) == "Part 1/a.mp3#99")
    }

    @Test func lettingGoInThePlayingTopicChangesNothing() {
        let pieces: [TimeInterval] = [0, 100, 250]
        #expect(TopicStudy.releaseTarget(playingAt: 140, releasedAt: 230, pieceStarts: pieces) == nil)
        #expect(TopicStudy.releaseTarget(playingAt: 140, releasedAt: 100, pieceStarts: pieces) == nil)
    }

    @Test func lettingGoInAnotherTopicStartsIt() {
        let pieces: [TimeInterval] = [0, 100, 250]
        #expect(TopicStudy.releaseTarget(playingAt: 140, releasedAt: 300, pieceStarts: pieces) == 250)
        #expect(TopicStudy.releaseTarget(playingAt: 140, releasedAt: 20, pieceStarts: pieces) == 0)
    }
}
