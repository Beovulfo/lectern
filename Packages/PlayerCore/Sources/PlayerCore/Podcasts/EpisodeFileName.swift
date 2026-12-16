import Foundation

/// File names for downloaded episodes. A date first ("2025-03-14 Title") keeps them in the order
/// they came out, oldest first, which is how a playlist plays.
public enum EpisodeFileName {
    /// "2025-03-14 How memory works", or the cleaned title alone when the feed has no date.
    public static func base(title: String, published: Date?) -> String {
        let name = clean(title)
        guard let published else { return name.isEmpty ? "Episode" : name }
        let day = published.formatted(.iso8601.year().month().day())
        return name.isEmpty ? day : "\(day) \(name)"
    }

    /// True when `folder` is named after the show, as Lectern names the folders it downloads into.
    public static func isFolder(_ folder: URL, for showTitle: String) -> Bool {
        let name = clean(showTitle)
        return !name.isEmpty && folder.lastPathComponent.lowercased() == name.lowercased()
    }

    /// A title that is safe as a file name on the iPhone and in iCloud Drive.
    public static func clean(_ title: String) -> String {
        let forbidden = CharacterSet(charactersIn: "/\\:*?\"<>|").union(.controlCharacters).union(.newlines)
        let replaced = title.unicodeScalars.map { forbidden.contains($0) ? " " : String($0) }.joined()
        let collapsed = replaced.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        var trimmed = collapsed.trimmingCharacters(in: CharacterSet(charactersIn: " .-"))
        if trimmed.count > 90 {
            trimmed = String(trimmed.prefix(90)).trimmingCharacters(in: CharacterSet(charactersIn: " .-"))
        }
        return trimmed
    }

    /// The audio file's extension: from its link when that is an audio file, else from its type, else mp3.
    public static func audioExtension(url: URL, mimeType: String?) -> String {
        let fromURL = url.pathExtension.lowercased()
        if PodcastLink.audioExtensions.contains(fromURL) { return fromURL }
        switch (mimeType ?? "").lowercased() {
        case "audio/mp4", "audio/x-m4a", "audio/m4a", "audio/aac+mp4": return "m4a"
        case "audio/x-m4b": return "m4b"
        case "audio/aac", "audio/aacp": return "aac"
        case "video/mp4": return "mp4"
        case "audio/ogg", "application/ogg": return "ogg"
        case "audio/opus": return "opus"
        case "audio/wav", "audio/x-wav": return "wav"
        default: return "mp3"
        }
    }
}
