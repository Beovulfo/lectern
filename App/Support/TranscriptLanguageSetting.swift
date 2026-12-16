import Foundation
import PlayerCore

/// The Settings choice of which language episodes are transcribed in (see `TranscriptLanguage`).
/// Voice notes don't follow it: each note is heard in every one of the person's languages.
enum TranscriptLanguageSetting {
    static let key = "transcriptLanguage"

    /// The saved choice; English when nothing was picked.
    static var current: TranscriptLanguage {
        TranscriptLanguage(stored: UserDefaults.standard.string(forKey: key))
    }

    /// "English", "Automatic" or the language's name ("Spanish (Spain)") in the person's language.
    static func label(for language: TranscriptLanguage) -> String {
        switch language {
        case .english: "English"
        case .automatic: "Automatic"
        case .fixed(let identifier): Locale.current.localizedString(forIdentifier: identifier) ?? identifier
        }
    }
}
