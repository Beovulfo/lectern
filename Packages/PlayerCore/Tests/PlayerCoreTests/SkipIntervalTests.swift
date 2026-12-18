import Testing
@testable import PlayerCore

@Suite("Skip intervals")
struct SkipIntervalTests {
    @Test(arguments: [
        (SkipInterval.back10, 100.0, 90.0),
        (.back10, 5.0, 0.0),
        (.forward10, 100.0, 110.0),
        (.forward10, 595.0, 600.0)
    ])
    func clampsToChapter(skip: SkipInterval, from: Double, expected: Double) {
        #expect(skip.target(from: from, duration: 600) == expected)
    }

    @Test func unknownDurationDoesNotClampForward() {
        #expect(SkipInterval.forward10.target(from: 10, duration: .nan) == 20)
    }
}
