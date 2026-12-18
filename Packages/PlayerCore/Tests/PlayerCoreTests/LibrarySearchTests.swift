import Testing
@testable import PlayerCore

struct LibrarySearchTests {
    @Test func matchesWordsIgnoringCaseAndAccents() {
        #expect(LibrarySearch.matches("celula", "Biología: la Célula"))
        #expect(LibrarySearch.matches("cell week", "Week 3 - Cells"))
        #expect(!LibrarySearch.matches("mitosis", "Week 3 - Cells"))
        #expect(!LibrarySearch.matches("  ", "anything"))
    }

    @Test func titlesStartingWithTheQueryComeFirst() {
        let all = [
            LibrarySearch.Episode(playlist: "Bio", chapterID: "1", title: "Intro to cells"),
            LibrarySearch.Episode(playlist: "Bio", chapterID: "2", title: "Cells and energy"),
            LibrarySearch.Episode(playlist: "Bio", chapterID: "3", title: "Plants")
        ]
        #expect(LibrarySearch.episodes(matching: "cells", in: all).map(\.chapterID) == ["2", "1"])
    }
}

struct LibraryChapterSearchTests {
    @Test func findsChaptersByTitleWithTheirEpisodeAndTime() {
        let episodes = [
            LibrarySearch.Episode(playlist: "Agents", chapterID: "a.mp3", title: "The agent loop",
                                  chapters: [.init(title: "When to stop", start: 640), .init(title: "Tools", start: 0)]),
            LibrarySearch.Episode(playlist: "Agents", chapterID: "b.mp3", title: "Budgets",
                                  chapters: [.init(title: "Stop conditions", start: 118)]),
        ]
        let hits = LibrarySearch.chapters(matching: "stop", in: episodes)
        #expect(hits.map(\.chapter.title) == ["When to stop", "Stop conditions"])
        #expect(hits[1].episode.chapterID == "b.mp3")
        #expect(hits[1].chapter.start == 118)
        #expect(LibrarySearch.chapters(matching: "nothing", in: episodes).isEmpty)
    }
}
