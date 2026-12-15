import Testing
@testable import PlayerCore

@Suite("Playlist navigation")
struct PlaylistNavigatorTests {
    @Test func autoAdvanceStopsAfterLastChapter() {
        var nav = PlaylistNavigator(count: 2)
        #expect(nav.chapterDidFinish() == 1)
        #expect(nav.chapterDidFinish() == nil)
        #expect(nav.currentIndex == 1)
    }

    @Test func previousRestartsWhenPastThreshold() {
        var nav = PlaylistNavigator(count: 3, currentIndex: 2)
        #expect(nav.previous(elapsed: 10) == .restartCurrent)
        #expect(nav.currentIndex == 2)
    }

    @Test func previousGoesBackNearStartOfChapter() {
        var nav = PlaylistNavigator(count: 3, currentIndex: 2)
        #expect(nav.previous(elapsed: 1) == .goTo(index: 1))
    }

    @Test func previousOnFirstChapterRestarts() {
        var nav = PlaylistNavigator(count: 3)
        #expect(nav.previous(elapsed: 0) == .restartCurrent)
    }

    @Test func initClampsIndexAndJumpRejectsOutOfRange() {
        var nav = PlaylistNavigator(count: 3, currentIndex: 9)
        #expect(nav.currentIndex == 2)
        #expect(nav.jump(to: 5) == false)
        #expect(nav.jump(to: 0))
        #expect(nav.currentIndex == 0)
    }
}
