import Foundation
import Testing
@testable import PlayerCore

@Suite("Combined playlists")
struct PlaylistSourcesTests {
    @Test func singleSourceKeepsPlainIDs() {
        #expect(PlaylistSources.chapterID(key: "", path: "a.mp3") == "a.mp3")
        #expect(PlaylistSources.locate("Part 1/a.mp3", keys: [""])! == (0, "Part 1/a.mp3"))
    }

    @Test func longestKeyWins() {
        let keys = ["Talks", "Talks 2"]
        #expect(PlaylistSources.locate("Talks 2/x.mp3", keys: keys)! == (1, "x.mp3"))
        #expect(PlaylistSources.locate("Talks/Part 1/x.mp3", keys: keys)! == (0, "Part 1/x.mp3"))
        #expect(PlaylistSources.locate("Other/x.mp3", keys: keys) == nil)
    }

    @Test func uniqueKeys() {
        #expect(PlaylistSources.uniqueKeys(["Talks", "talks", "A/B", ""]) == ["Talks", "talks 2", "A B", "Playlist"])
    }

    @Test func combineKeepsProgressAndOrder() {
        let first = PlaylistCombine.Part(
            keys: [""], names: ["Better Human"],
            progress: PlaylistProgress(finished: ["1.mp3"], positions: ["2.mp3": 30], flagged: ["2.mp3"]),
            chapterIDs: ["1.mp3", "2.mp3"])
        let second = PlaylistCombine.Part(
            keys: [""], names: ["Interviews"],
            progress: PlaylistProgress(fractions: ["b.mp3": 0.5], order: ["b.mp3", "a.mp3"], hidden: ["c.mp3"]),
            chapterIDs: ["b.mp3", "a.mp3"])
        let result = PlaylistCombine.combine([first, second])
        #expect(result.keys == ["Better Human", "Interviews"])
        #expect(result.progress.finished == ["Better Human/1.mp3"])
        #expect(result.progress.positions == ["Better Human/2.mp3": 30])
        #expect(result.progress.flagged == ["Better Human/2.mp3"])
        #expect(result.progress.fractions == ["Interviews/b.mp3": 0.5])
        #expect(result.progress.hidden == ["Interviews/c.mp3"])
        #expect(result.progress.order == ["Better Human/1.mp3", "Better Human/2.mp3", "Interviews/b.mp3", "Interviews/a.mp3"])

        let back = PlaylistCombine.split(result.progress, keys: result.keys, source: 1)
        #expect(back.fractions == ["b.mp3": 0.5])
        #expect(back.order == ["b.mp3", "a.mp3"])
        #expect(back.finished.isEmpty)
    }

    @Test func combiningACombinedPlaylistFlattensIt() {
        let combined = PlaylistCombine.Part(
            keys: ["A", "B"], names: ["A", "B"],
            progress: PlaylistProgress(finished: ["A/1.mp3", "B/2.mp3"]), chapterIDs: ["A/1.mp3", "B/2.mp3"])
        let single = PlaylistCombine.Part(keys: [""], names: ["A"], progress: PlaylistProgress(finished: ["3.mp3"]),
                                          chapterIDs: ["3.mp3"])
        let result = PlaylistCombine.combine([combined, single])
        #expect(result.keys == ["A", "B", "A 2"])
        #expect(result.progress.finished == ["A/1.mp3", "B/2.mp3", "A 2/3.mp3"])
    }
}
