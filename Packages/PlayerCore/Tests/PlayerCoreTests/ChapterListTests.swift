import Testing
@testable import PlayerCore

@Suite("Chapter list")
struct ChapterListTests {
    @Test func sortsNumbersNaturallyAndDropsNonAudio() {
        let chapters = ChapterList.make(fromFileNames: [
            "10 - Review.mp3", "2 - Memory.m4a", "1 - Intro.MP3", "notes.txt", ".DS_Store", "cover.jpg"
        ])
        #expect(chapters.map(\.title) == ["1 - Intro", "2 - Memory", "10 - Review"])
    }

    @Test func titleDropsExtension() {
        #expect(Chapter(fileName: "Lesson 3.mp3").title == "Lesson 3")
    }
}
