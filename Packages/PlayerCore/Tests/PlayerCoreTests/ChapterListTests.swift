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

    @Test func displayTitleDropsLeadingSortNumber() {
        let titles = ["01 Welcome", "2 - Memory", "03_Recall", "4. Review", "10", "Lesson 3", "2024Notes"]
        #expect(titles.map { Chapter(fileName: "\($0).mp3").displayTitle }
            == ["Welcome", "Memory", "Recall", "Review", "10", "Lesson 3", "2024Notes"])
    }

    @Test func displayTitleDropsADownloadedEpisodesDate() {
        #expect(Chapter(fileName: "2026-11-09 How to truly listen.mp3").displayTitle == "How to truly listen")
    }

    @Test func walksSubfoldersFilesFirstThenFoldersInNaturalOrder() {
        let chapters = ChapterList.make(fromRelativePaths: [
            "Part 10/01.mp3",
            "Part 2/02 Second.mp3",
            "Part 2/01 First.mp3",
            "Part 2",
            "Part 2/Extras/Bonus.mp3",
            "Welcome.mp3",
            "Part 2/notes.pdf"
        ])
        #expect(chapters.map(\.id) == [
            "Welcome.mp3",
            "Part 2/01 First.mp3",
            "Part 2/02 Second.mp3",
            "Part 2/Extras/Bonus.mp3",
            "Part 10/01.mp3"
        ])
    }

    @Test func skipsHiddenFoldersAndResolvesICloudPlaceholders() {
        let chapters = ChapterList.make(fromRelativePaths: [
            ".Trash/old.mp3",
            "Part 1/.02 Later.mp3.icloud",
            "Part 1/01 Now.mp3"
        ])
        #expect(chapters.map(\.id) == ["Part 1/01 Now.mp3", "Part 1/02 Later.mp3"])
    }

    @Test func chapterKnowsItsSection() {
        let nested = Chapter(relativePath: "Part 1/Week 2/03 Recall.mp3")
        #expect(nested.title == "03 Recall")
        #expect(nested.section == "Part 1/Week 2")
        #expect(nested.sectionTitle == "Part 1 / Week 2")
        #expect(Chapter(relativePath: "Intro.mp3").sectionTitle == nil)
    }

    @Test func groupsConsecutiveChaptersIntoSections() {
        let chapters = ChapterList.make(fromRelativePaths: [
            "Intro.mp3", "A/1.mp3", "A/2.mp3", "B/1.mp3"
        ])
        let sections = ChapterList.sections(of: chapters)
        #expect(sections == [
            ChapterSection(title: nil, indices: 0..<1),
            ChapterSection(title: "A", indices: 1..<3),
            ChapterSection(title: "B", indices: 3..<4)
        ])
        #expect(ChapterList.sections(of: []).isEmpty)
    }
}

@Suite("Audio formats")
struct AudioFormatTests {
    @Test(arguments: ["mp3", "M4A", "m4b", "aac", "wav", "aiff", "aif", "caf", "flac", "alac", "amr", "ac3",
                      "mp2", "mp4", "m4v", "mov", "3gp", "3g2"])
    func knownFormatsDoNotDependOnSystemRegistry(ext: String) {
        #expect(ChapterList.isAudioFile("Episode.\(ext)"))
        #expect(AudioFileFormat.canImport(extension: ext, systemRecognizesAudio: { _ in
            Issue.record("Known extensions must not need the registry")
            return false
        }))
    }

    @Test(arguments: ["ogg", "OGA", "opus", "spx", "wma", "mka", "webm", "ape", ""])
    func unsupportedFormatsOverrideSystemRegistry(ext: String) {
        #expect(!AudioFileFormat.canImport(extension: ext, systemRecognizesAudio: { _ in
            Issue.record("Blocked extensions must not need the registry")
            return true
        }))
    }

    @Test func additionalLocalFormatsCanUseTheRegistry() {
        #expect(AudioFileFormat.canImport(extension: "OTHER", systemRecognizesAudio: { $0 == "other" }))
        #expect(!AudioFileFormat.canImport(extension: "OTHER", systemRecognizesAudio: { _ in false }))
    }

    @Test func skipsEverythingElse() {
        for name in ["a.ogg", "a.opus", "a.wma", "a.txt", "a.notes.md", "a.jpg", "a.srt", "a.vtt", "noext"] {
            #expect(!ChapterList.isAudioFile(name), "\(name)")
        }
    }

    @Test func mixedFormatFolderKeepsAudioAndRejectsSidecars() {
        let paths = ["01 Intro.MP3", "02 Lesson.m4b", "03 Lesson.WAV", "Part 2/.01 Later.flac.icloud",
                     "02 Lesson.vtt", "02 Lesson.chapters.vtt", "Part 2/old.ogg", "Part 2/notes.pdf"]
        #expect(ChapterList.make(fromRelativePaths: paths).map(\.id) ==
                ["01 Intro.MP3", "02 Lesson.m4b", "03 Lesson.WAV", "Part 2/01 Later.flac"])
    }
}
