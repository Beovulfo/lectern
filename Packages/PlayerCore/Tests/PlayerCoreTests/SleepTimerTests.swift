import Testing
@testable import PlayerCore

@Suite("Sleep timer")
struct SleepTimerTests {
    @Test func fadesOverTheLastTenSeconds() {
        #expect(SleepTimer.volume(remaining: 600) == 1)
        #expect(SleepTimer.volume(remaining: 10) == 1)
        #expect(SleepTimer.volume(remaining: 5) == 0.5)
        #expect(SleepTimer.volume(remaining: 0) == 0)
        #expect(SleepTimer.volume(remaining: -3) == 0)
    }

    @Test func presetsMatchTheMenu() {
        #expect(SleepTimer.presets.map(\.label) == ["5 min", "15 min", "30 min", "45 min", "60 min", "End of chapter"])
    }
}
