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
