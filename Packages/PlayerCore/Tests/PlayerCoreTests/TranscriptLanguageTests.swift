import Testing
@testable import PlayerCore

struct TranscriptLanguageTests {
    @Test func defaultsToEnglish() {
        #expect(TranscriptLanguage(stored: nil) == .english)
        #expect(TranscriptLanguage(stored: "") == .english)
        #expect(TranscriptLanguage(stored: "en-GB") == .english)
    }

    @Test func roundTripsEveryChoice() {
        for choice in [TranscriptLanguage.english, .automatic, .fixed("es-ES")] {
            #expect(TranscriptLanguage(stored: choice.stored) == choice)
        }
    }

    @Test func usesThePersonsEnglish() {
        #expect(TranscriptLanguage.englishIdentifier(preferred: ["es-ES", "en-GB"]) == "en-GB")
        #expect(TranscriptLanguage.englishIdentifier(preferred: ["es-ES", "ca-ES"]) == "en-US")
    }
}
