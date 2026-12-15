import Testing
@testable import PlayerCore

@Suite("Bookmark navigation")
struct BookmarkNavigationTests {
    private let spots = [BookmarkSpot(chapterIndex: 2, position: 5),
                         BookmarkSpot(chapterIndex: 0, position: 30),
                         BookmarkSpot(chapterIndex: 0, position: 90)]

    @Test func nextGoesForwardAcrossChapters() {
        let now = BookmarkSpot(chapterIndex: 0, position: 90)
        #expect(BookmarkNavigation.next(after: now, in: spots) == BookmarkSpot(chapterIndex: 2, position: 5))
        #expect(BookmarkNavigation.next(after: BookmarkSpot(chapterIndex: 2, position: 6), in: spots) == nil)
    }

    @Test func previousSkipsTheOneJustPlayed() {
        let justAfter = BookmarkSpot(chapterIndex: 0, position: 91)
        #expect(BookmarkNavigation.previous(before: justAfter, in: spots) == BookmarkSpot(chapterIndex: 0, position: 30))
        let later = BookmarkSpot(chapterIndex: 1, position: 0)
        #expect(BookmarkNavigation.previous(before: later, in: spots) == BookmarkSpot(chapterIndex: 0, position: 90))
    }
}
