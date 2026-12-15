import Testing
@testable import PlayerCore

struct AutoTranscribeTests {
    private let base = AutoTranscribe.Situation(enabled: true, isPlaying: true, duration: 12 * 60, hasTranscript: false,
                                                lowPower: false, alreadyTried: false, busy: false)

    @Test func startsForAShortPlayingEpisodeWithoutATranscript() {
        #expect(AutoTranscribe.shouldStart(base))
    }

    @Test func waitsForATapOnLongEpisodes() {
        var long = base
        long.duration = 20 * 60
        #expect(!AutoTranscribe.shouldStart(long))
        var unknown = base
        unknown.duration = 0
        #expect(!AutoTranscribe.shouldStart(unknown))
    }

    @Test func neverStartsWhenItWouldWasteWork() {
        let blockers: [WritableKeyPath<AutoTranscribe.Situation, Bool>] = [\.hasTranscript, \.lowPower, \.alreadyTried, \.busy]
        for blocker in blockers {
            var situation = base
            situation[keyPath: blocker] = true
            #expect(!AutoTranscribe.shouldStart(situation))
        }
        for off in [\AutoTranscribe.Situation.enabled, \.isPlaying] as [WritableKeyPath<AutoTranscribe.Situation, Bool>] {
            var situation = base
            situation[keyPath: off] = false
            #expect(!AutoTranscribe.shouldStart(situation))
        }
    }
}
