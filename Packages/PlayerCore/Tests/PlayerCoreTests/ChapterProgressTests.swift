import Testing
@testable import PlayerCore

@Suite("Listened chapters")
struct ChapterProgressTests {
    @Test func listenedFromNinetyFivePercent() {
        #expect(!ChapterProgress.isListened(position: 94, duration: 100))
        #expect(ChapterProgress.isListened(position: 95, duration: 100))
        #expect(!ChapterProgress.isListened(position: 50, duration: 0), "unknown length never counts")
    }

    @Test func statusPrefersListenedThenPartial() {
        #expect(ChapterProgress.status(isListened: true, fraction: 0.3) == .listened)
        #expect(ChapterProgress.status(isListened: false, fraction: 0.3) == .partial(0.3))
        #expect(ChapterProgress.status(isListened: false, fraction: 0) == .unplayed)
        #expect(ChapterProgress.status(isListened: false, fraction: nil) == .unplayed)
        #expect(ChapterProgress.status(isListened: false, fraction: 1.4) == .partial(1))
    }

    @Test func resumePointSkipsTheVeryStartAndTheEnd() {
        #expect(ChapterProgress.resumePoint(position: 3, duration: 600) == nil)
        #expect(ChapterProgress.resumePoint(position: 120, duration: 600) == 120)
        #expect(ChapterProgress.resumePoint(position: 590, duration: 600) == nil)
    }

    @Test func countIgnoresHiddenChapters() {
        #expect(ChapterProgress.listenedCount(of: ["a", "b", "c"], listened: ["a", "c", "gone"]) == 2)
    }

    @Test func queuePicksWhatIsLeftOrFlagged() {
        let ids = ["a", "b", "c", "d"]
        #expect(ChapterProgress.queue(chapterIDs: ids, listened: ["a", "c"], flagged: ["d"], focus: .unlistened)
            == [1, 3])
        #expect(ChapterProgress.queue(chapterIDs: ids, listened: ["a", "c"], flagged: ["a", "d"], focus: .flagged)
            == [0, 3])
    }
}
