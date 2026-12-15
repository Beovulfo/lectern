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

@Suite("Focused run (Play what's left)")
struct FocusedRunTests {
    @Test func startsAtFirstAndSkipsChaptersOutsideTheRun() {
        var nav = PlaylistNavigator(count: 6, currentIndex: 4)
        #expect(nav.startFocus([5, 1, 3, 9]) == 1)
        #expect(nav.focus == [1, 3, 5])
        #expect(nav.focusRemaining == 3)
        #expect(nav.next() == 3)
        #expect(nav.chapterDidFinish() == 5)
        #expect(nav.hasNext == false)
        #expect(nav.chapterDidFinish() == nil)
        #expect(nav.focus == nil, "the run ends after its last chapter")
        #expect(nav.currentIndex == 5)
    }

    @Test func previousStaysInsideTheRun() {
        var nav = PlaylistNavigator(count: 6)
        nav.startFocus([1, 4])
        nav.next()
        #expect(nav.previous(elapsed: 1) == .goTo(index: 1))
        #expect(nav.previous(elapsed: 1) == .restartCurrent, "nothing before the first chapter of the run")
        #expect(nav.hasPrevious == false)
    }

    @Test func jumpingOutsideTheRunEndsIt() {
        var nav = PlaylistNavigator(count: 6)
        nav.startFocus([1, 4])
        nav.jump(to: 4)
        #expect(nav.focus == [1, 4])
        nav.jump(to: 2)
        #expect(nav.focus == nil)
        #expect(nav.next() == 3)
    }

    @Test func emptyRunDoesNothing() {
        var nav = PlaylistNavigator(count: 3, currentIndex: 2)
        #expect(nav.startFocus([]) == nil)
        #expect(nav.focus == nil)
        #expect(nav.currentIndex == 2)
    }
}
