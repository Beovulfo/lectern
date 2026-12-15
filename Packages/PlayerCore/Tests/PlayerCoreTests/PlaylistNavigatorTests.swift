import Testing
@testable import PlayerCore

@Suite("Playlist navigation")
struct PlaylistNavigatorTests {
    @Test func autoAdvanceStopsAfterLastChapter() {
        var nav = PlaylistNavigator(count: 2)
        let first = nav.chapterDidFinish()
        let second = nav.chapterDidFinish()
        #expect(first == 1)
        #expect(second == nil)
        #expect(nav.currentIndex == 1)
    }

    @Test func previousRestartsWhenPastThreshold() {
        var nav = PlaylistNavigator(count: 3, currentIndex: 2)
        let action = nav.previous(elapsed: 10)
        #expect(action == .restartCurrent)
        #expect(nav.currentIndex == 2)
    }

    @Test func previousGoesBackNearStartOfChapter() {
        var nav = PlaylistNavigator(count: 3, currentIndex: 2)
        let action = nav.previous(elapsed: 1)
        #expect(action == .goTo(index: 1))
    }

    @Test func previousOnFirstChapterRestarts() {
        var nav = PlaylistNavigator(count: 3)
        let action = nav.previous(elapsed: 0)
        #expect(action == .restartCurrent)
    }

    @Test func initClampsIndexAndJumpRejectsOutOfRange() {
        var nav = PlaylistNavigator(count: 3, currentIndex: 9)
        #expect(nav.currentIndex == 2)
        let outOfRange = nav.jump(to: 5)
        let inRange = nav.jump(to: 0)
        #expect(outOfRange == false)
        #expect(inRange)
        #expect(nav.currentIndex == 0)
    }
}
