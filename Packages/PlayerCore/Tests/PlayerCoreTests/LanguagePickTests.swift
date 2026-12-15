import Testing
@testable import PlayerCore

struct LanguagePickTests {
    @Test func keepsOneEntryPerLanguageInOrder() {
        let candidates = LanguagePick.candidates(preferred: ["es-ES", "en-GB", "es-MX", "en_US", "ca-ES", "fr-FR"])
        #expect(candidates == ["es-ES", "en-GB", "ca-ES"])
    }

    @Test func picksTheMostConfidentAttemptThatHeardWords() {
        #expect(LanguagePick.best([(0.41, 30), (0.88, 25), (0.95, 0)]) == 1)
        #expect(LanguagePick.best([(0.7, 10), (0.7, 12)]) == 0)
        #expect(LanguagePick.best([(0.9, 0)]) == nil)
    }
}
