import Foundation

/// Which language episodes are transcribed in. English unless the person picks another one.
public enum TranscriptLanguage: Hashable, Sendable {
    /// English, in the person's own variety when they have one among their languages.
    case english
    /// Guessed among the person's languages from the first seconds of the episode.
    case automatic
    /// One language, by its locale identifier ("es-ES").
    case fixed(String)

    static let automaticValue = "automatic"

    /// Reads the saved setting. Nothing saved, or English, means English.
    public init(stored: String?) {
        switch stored {
        case nil, "": self = .english
        case Self.automaticValue: self = .automatic
        case let identifier?:
            self = identifier.lowercased().hasPrefix("en") ? .english : .fixed(identifier)
        }
    }

    /// What is saved for this choice.
    public var stored: String {
        switch self {
        case .english: ""
        case .automatic: Self.automaticValue
        case .fixed(let identifier): identifier
        }
    }

    /// The English to transcribe in: the first English among the person's languages
    /// ("en-GB"), or American English when they have none.
    public static func englishIdentifier(preferred: [String]) -> String {
        preferred.first { $0.lowercased().hasPrefix("en") } ?? "en-US"
    }
}
