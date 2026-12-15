import Testing
@testable import PlayerCore

@Suite("Skip intervals")
struct SkipIntervalTests {
    @Test(arguments: [
        (SkipInterval.back15, 100.0, 85.0),
        (.back30, 10.0, 0.0),
        (.forward15, 100.0, 115.0),
        (.forward30, 590.0, 600.0)
    ])
    func clampsToChapter(skip: SkipInterval, from: Double, expected: Double) {
        #expect(skip.target(from: from, duration: 600) == expected)
    }

    @Test func unknownDurationDoesNotClampForward() {
        #expect(SkipInterval.forward30.target(from: 10, duration: .nan) == 40)
    }
}
