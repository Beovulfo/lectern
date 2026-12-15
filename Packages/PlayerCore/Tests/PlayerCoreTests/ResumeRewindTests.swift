import Testing
@testable import PlayerCore

struct ResumeRewindTests {
    @Test func stepsBackMoreAfterLongerPauses() {
        #expect(ResumeRewind.seconds(afterPause: 10) == 0)
        #expect(ResumeRewind.seconds(afterPause: 60) == 5)
        #expect(ResumeRewind.seconds(afterPause: 1800) == 5)
        #expect(ResumeRewind.seconds(afterPause: 7200) == 15)
    }
}
