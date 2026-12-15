import Foundation
import Testing
@testable import PlayerCore

struct SyncedPositionTests {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func keysRoundTrip() {
        let key = SyncedPosition.key(forPlaylist: "Biology 101")
        #expect(SyncedPosition.playlistName(forKey: key) == "Biology 101")
        #expect(SyncedPosition.playlistName(forKey: "palette") == nil)
    }

    @Test func newerOnlyWhenClearlyLater() {
        let remote = SyncedPosition(chapterIndex: 2, position: 40, finishedChapterIDs: [], updatedAt: base)
        #expect(remote.isNewer(than: nil))
        #expect(remote.isNewer(than: base.addingTimeInterval(-60)))
        #expect(!remote.isNewer(than: base))
        #expect(!remote.isNewer(than: base.addingTimeInterval(-0.5)))
        #expect(!remote.isNewer(than: base.addingTimeInterval(60)))
    }

    @Test func newerListenedChaptersWinSoUnmarkingSyncs() {
        let remote = SyncedPosition(chapterIndex: 0, position: 0, finishedChapterIDs: ["b", "c"], updatedAt: base)
        #expect(remote.mergedFinished(with: ["a", "b"]) == ["b", "c"])
    }

    @Test func encodesAndDecodes() throws {
        let original = SyncedPosition(chapterIndex: 3, position: 12.5, finishedChapterIDs: ["x"], updatedAt: base)
        let data = try original.encoded()
        #expect(SyncedPosition.decode(data) == original)
        #expect(SyncedPosition.decode(Data("nope".utf8)) == nil)
    }
}
