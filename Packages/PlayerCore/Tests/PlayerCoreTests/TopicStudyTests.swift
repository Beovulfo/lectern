import Foundation
import Testing
@testable import PlayerCore

struct TopicStudyTests {
    let topics = [
        EpisodeMarker(title: "Why cramming feels good", start: 0),
        EpisodeMarker(title: "Blocked vs interleaved", start: 100),
        EpisodeMarker(title: "The classic study", start: 250),
    ]

    @Test func keysUseChapterAndWholeSeconds() {
        #expect(TopicStudy.key(chapterID: "Part 1/a.mp3", topic: EpisodeMarker(title: "X", start: 99.4)) == "Part 1/a.mp3#99")
    }

    @Test func listeningPastATopicsEndCoversIt() {
        #expect(TopicStudy.finished(from: 99.5, to: 100.2, in: topics, duration: 400) == 0)
        #expect(TopicStudy.finished(from: 120, to: 120.5, in: topics, duration: 400) == nil)
        // The last topic counts near the end of the episode.
        #expect(TopicStudy.finished(from: 379.8, to: 380.3, in: topics, duration: 400) == 2)
    }

    @Test func jumpsCoverNothing() {
        #expect(TopicStudy.finished(from: 10, to: 250, in: topics, duration: 400) == nil)
        #expect(TopicStudy.finished(from: 101, to: 99, in: topics, duration: 400) == nil)
    }

    @Test func runJoinsTouchingTopics() {
        #expect(TopicStudy.run(of: [2, 0], in: topics, duration: 400) == [0..<100, 250..<400])
        #expect(TopicStudy.run(of: [1, 2], in: topics, duration: 400) == [100..<400])
        #expect(TopicStudy.run(of: [7], in: topics, duration: 400).isEmpty)
    }

    @Test func runStepsSkipWhatIsNotFlagged() {
        let run: [Range<TimeInterval>] = [0..<100, 250..<400]
        #expect(TopicStudy.step(in: run, at: 50) == .carryOn)
        #expect(TopicStudy.step(in: run, at: 100) == .jump(to: 250))
        #expect(TopicStudy.step(in: run, at: 400) == .finished)
        #expect(TopicStudy.step(in: [], at: 10) == .carryOn)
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

    @Test func groupsNotesUnderTheirTopic() {
        let groups = TopicStudy.group(positions: [151, 10, 260, 120], in: topics)
        #expect(groups == [1: [0, 3], 0: [1], 2: [2]])
    }

    @Test func outlineListsTopicsWithNotes() {
        let text = TopicStudy.outline(
            title: ("Interleaving", "Study Skills"), topics: topics, covered: [0], flagged: [2],
            items: [
                .init(position: 151, text: "Mixing feels slower. ", isBookmark: false),
                .init(position: 42, text: nil, isBookmark: true),
            ]
        )
        #expect(text == """
        Interleaving (Study Skills)
        Topics: 1 of 3 covered

        1. ✓ Why cramming feels good [0:00]
           • Bookmark at 0:42
        2. Blocked vs interleaved [1:40]
           • Note at 2:31: Mixing feels slower.
        3. ⚑ The classic study [4:10]

        """)
    }
}
