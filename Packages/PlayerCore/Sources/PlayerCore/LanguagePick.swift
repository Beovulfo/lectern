import Foundation

/// Chooses which of the person's languages a recording is spoken in.
public enum LanguagePick {
    /// The person's languages in order of preference, one per language ("es-ES" and "es-MX"
    /// count once), at most `limit`, so detection never tries more than a few.
    public static func candidates(preferred: [String], limit: Int = 3) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for identifier in preferred {
            let language = identifier.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? identifier
            guard !language.isEmpty, seen.insert(language.lowercased()).inserted else { continue }
            result.append(identifier)
            if result.count == limit { break }
        }
        return result
    }

    /// The attempt the recogniser was most sure of, among those that heard any words.
    /// Ties go to the earlier, more preferred language.
    public static func best(_ attempts: [(confidence: Double, characters: Int)]) -> Int? {
        var bestIndex: Int?
        for (index, attempt) in attempts.enumerated() where attempt.characters > 0 {
            if let current = bestIndex, attempts[current].confidence >= attempt.confidence { continue }
            bestIndex = index
        }
        return bestIndex
    }
}
