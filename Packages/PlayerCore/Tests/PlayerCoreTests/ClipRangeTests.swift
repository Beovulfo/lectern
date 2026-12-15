import Foundation
import Testing
@testable import PlayerCore

struct ClipRangeTests {
    @Test func defaultsToTheLastThirtySeconds() {
        let range = ClipRange(endingAt: 600, episodeLength: 1200)
        #expect(range.start == 570)
        #expect(range.end == 600)
    }

    @Test func earlyPositionStartsAtZero() {
        let range = ClipRange(endingAt: 10, episodeLength: 1200)
        #expect(range.start == 0)
        #expect(range.end == 30)
    }

    @Test func shortEpisodeIsClippedWhole() {
        let range = ClipRange(endingAt: 5, episodeLength: 12)
        #expect(range.start == 0)
        #expect(range.end == 12)
    }

    @Test func lengthStaysWithinLimits() {
        var range = ClipRange(endingAt: 600, episodeLength: 1200)
        range.setStart(0)
        #expect(range.length == ClipRange.maximumLength)
        range.setStart(599)
        #expect(range.length == ClipRange.minimumLength)
        range.setEnd(5000)
        #expect(range.end == range.start + ClipRange.maximumLength)
        range.setEnd(0)
        #expect(range.length == ClipRange.minimumLength)
    }

    @Test func fileNameIsSafeAndTimed() {
        let range = ClipRange(endingAt: 780, episodeLength: 5000)
        #expect(range.fileName(episodeTitle: "Week 3: Cells/Organelles") == "Week 3  Cells Organelles, 12.30–13.00 – Lectern.m4a")
        #expect(ClipRange.stamp(3909) == "1.05.09")
    }
}
