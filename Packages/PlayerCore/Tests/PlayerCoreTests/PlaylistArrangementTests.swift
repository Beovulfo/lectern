import Testing
@testable import PlayerCore

struct PlaylistArrangementTests {
    private let chapters = ["a.mp3", "b.mp3", "c.mp3", "d.mp3"].map { Chapter(relativePath: $0) }

    @Test func keepsNaturalOrderWithoutEdits() {
        #expect(PlaylistArrangement.arranged(chapters, order: [], hidden: []).map(\.id)
            == ["a.mp3", "b.mp3", "c.mp3", "d.mp3"])
    }

    @Test func appliesOrderThenAppendsNewFiles() {
        let result = PlaylistArrangement.arranged(chapters, order: ["c.mp3", "a.mp3", "gone.mp3"], hidden: [])
        #expect(result.map(\.id) == ["c.mp3", "a.mp3", "b.mp3", "d.mp3"])
    }

    @Test func leavesOutRemovedEpisodes() {
        let result = PlaylistArrangement.arranged(chapters, order: ["d.mp3", "b.mp3"], hidden: ["b.mp3", "a.mp3"])
        #expect(result.map(\.id) == ["d.mp3", "c.mp3"])
    }

    @Test func uniqueNamesAvoidClashes() {
        #expect(PlaylistArrangement.uniqueFileName("Talk.mp3", existing: []) == "Talk.mp3")
        #expect(PlaylistArrangement.uniqueFileName("Talk.mp3", existing: ["Talk.mp3", "Talk 2.mp3"]) == "Talk 3.mp3")
    }
}
