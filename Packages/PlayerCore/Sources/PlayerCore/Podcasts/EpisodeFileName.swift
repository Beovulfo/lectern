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
        // Preserve known unsupported suffixes too so the episode picker can reject them.
        if AudioFileFormat.supportedExtensions.contains(fromURL)
            || AudioFileFormat.unsupportedExtensions.contains(fromURL) { return fromURL }
        let contentType = (mimeType ?? "").split(separator: ";", maxSplits: 1).first?
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        return extensionsByMIMEType[contentType] ?? "mp3"
    }

    private static let extensionsByMIMEType: [String: String] = [
        "audio/mp4": "m4a", "audio/x-m4a": "m4a", "audio/m4a": "m4a", "audio/aac+mp4": "m4a",
        "audio/x-m4b": "m4b", "audio/aac": "aac", "audio/aacp": "aac", "video/mp4": "mp4",
        "audio/ogg": "ogg", "application/ogg": "ogg", "audio/opus": "opus",
        "audio/wav": "wav", "audio/x-wav": "wav", "audio/flac": "flac", "audio/x-flac": "flac",
        "audio/aiff": "aiff", "audio/x-aiff": "aiff", "audio/caf": "caf", "audio/x-caf": "caf",
        "audio/amr": "amr", "audio/ac3": "ac3", "audio/ac-3": "ac3", "audio/x-ms-wma": "wma",
        "audio/wma": "wma", "audio/webm": "webm", "video/webm": "webm"
    ]
}
