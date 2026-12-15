import Testing
@testable import PlayerCore

struct ExtrasAccessTests {
    @Test(arguments: Extra.allCases)
    func everythingIsOpenWhenNothingNeedsTheUnlock(extra: Extra) {
        #expect(ExtrasAccess.isAvailable(extra, needingUnlock: [], unlocked: false))
    }

    @Test(arguments: Extra.allCases)
    func lockedExtrasOpenAfterTheUnlock(extra: Extra) {
        let all = Set(Extra.allCases)
        #expect(!ExtrasAccess.isAvailable(extra, needingUnlock: all, unlocked: false))
        #expect(ExtrasAccess.isAvailable(extra, needingUnlock: all, unlocked: true))
    }

    @Test func onlyTheListedExtrasAreLocked() {
        let locked: Set<Extra> = [.stats, .sync]
        let open = Extra.allCases.filter { ExtrasAccess.isAvailable($0, needingUnlock: locked, unlocked: false) }
        #expect(Set(open) == [.clips, .themes])
    }
}
