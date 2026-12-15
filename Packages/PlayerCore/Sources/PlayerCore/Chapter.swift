import Foundation

/// One audio file in a playlist folder.
public struct Chapter: Identifiable, Hashable, Sendable {
    /// The file name, unique within its folder.
    public let id: String
    /// A display title: the file name without its extension.
    public let title: String

    public init(fileName: String) {
        self.id = fileName
        self.title = (fileName as NSString).deletingPathExtension
    }

    public var fileName: String { id }
}

public enum ChapterList {
    /// Audio formats iOS plays natively through AVFoundation.
    public static let supportedExtensions: Set<String> = [
        "mp3", "m4a", "m4b", "aac", "wav", "aif", "aiff", "caf", "flac"
    ]

    public static func isAudioFile(_ fileName: String) -> Bool {
        let ext = (fileName as NSString).pathExtension.lowercased()
        return supportedExtensions.contains(ext)
    }

    /// Builds the ordered chapter list from the file names in a folder.
    /// Non-audio and hidden files are dropped; numbers sort naturally (2 before 10).
    public static func make(fromFileNames names: [String]) -> [Chapter] {
        names
            .filter { !$0.hasPrefix(".") && isAudioFile($0) }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map(Chapter.init(fileName:))
    }
}
