import Foundation
import UniformTypeIdentifiers

/// One audio file in a playlist folder, possibly inside a subfolder.
public struct Chapter: Identifiable, Hashable, Sendable {
    /// The file's path relative to the playlist folder, such as "Part 1/01 Intro.mp3".
    /// Unique within the playlist; for files at the top level it is just the file name.
    public let id: String
    /// A display title: the file name without its extension.
    public let title: String
    /// The subfolder path the file sits in, such as "Part 1" or "Part 1/Week 2"; empty at the top level.
    public let section: String
    /// A name given in Lectern (by the person's AI, through the connector), shown instead of the
    /// file's title. The file itself is never renamed.
    public var customTitle: String?

    public init(relativePath: String) {
        self.id = relativePath
        let path = relativePath as NSString
        self.title = (path.lastPathComponent as NSString).deletingPathExtension
        let folder = path.deletingLastPathComponent
        self.section = folder == "." ? "" : folder
    }

    public init(fileName: String) {
        self.init(relativePath: fileName)
    }

    public var relativePath: String { id }

    /// This chapter with a name given in Lectern; nil or empty shows the file's title.
    public func named(_ name: String?) -> Chapter {
        var copy = self
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        copy.customTitle = trimmed.isEmpty ? nil : trimmed
        return copy
    }

    /// The title shown to people: a name given in Lectern, else the file's title.
    public var displayTitle: String { customTitle ?? fileTitle }

    /// The file's title without a leading sort number such as "01 ", "2 - " or "03_".
    /// Titles that are only a number keep it.
    public var fileTitle: String {
        // A downloaded episode starts with its date ("2026-11-09 Title"); that goes as a whole.
        guard let match = title.firstMatch(of: /^\d{4}-\d{2}-\d{2}\s+|^\d+\s*[-._:)]?\s+|^\d+[-._:)]\s*/) else { return title }
        let rest = title[match.range.upperBound...]
        return rest.isEmpty ? title : String(rest)
    }

    /// The section shown to people: subfolders joined with " / ", nil at the top level.
    public var sectionTitle: String? {
        section.isEmpty ? nil : section.split(separator: "/").joined(separator: " / ")
    }
}

/// A run of consecutive chapters from the same subfolder.
public struct ChapterSection: Equatable, Sendable {
    /// nil for chapters at the top level of the playlist folder.
    public let title: String?
    /// Indices into the playlist's chapter list.
    public let indices: Range<Int>

    public init(title: String?, indices: Range<Int>) {
        self.title = title
        self.indices = indices
    }
}

public enum ChapterList {
    /// Audio and video containers AVFoundation plays, beyond what the system calls audio.
    static let extraExtensions: Set<String> = ["mp4", "m4v", "mov", "3gp", "3g2"]
    /// Audio the system knows but AVFoundation can't play: Ogg, Opus in Ogg, Windows Media, Matroska.
    static let unplayableExtensions: Set<String> = ["ogg", "oga", "opus", "spx", "wma", "mka", "webm", "ape"]

    /// True for files AVFoundation plays: anything the system types as audio (mp3, m4a, m4b, aac,
    /// wav, aiff, caf, flac, alac, amr, ac3, mp2…) and the audio in mp4, mov and 3gp files.
    public static func isAudioFile(_ fileName: String) -> Bool {
        let ext = (fileName as NSString).pathExtension.lowercased()
        guard !ext.isEmpty, !unplayableExtensions.contains(ext) else { return false }
        if extraExtensions.contains(ext) { return true }
        return UTType(filenameExtension: ext)?.conforms(to: .audio) == true
    }

    /// Builds the ordered chapter list from the file names in a single folder.
    public static func make(fromFileNames names: [String]) -> [Chapter] {
        make(fromRelativePaths: names)
    }

    /// Builds the ordered chapter list from every path under a folder, subfolders included.
    ///
    /// - Paths use "/" between folders, as `FileManager.subpathsOfDirectory` returns them.
    /// - iCloud placeholders (".Name.mp3.icloud") count as the file they stand for.
    /// - Hidden files and anything inside hidden folders are dropped, as are non-audio files
    ///   and the voice-note recordings in `NotesDocument.audioFolder`, at any depth: a parent of a
    ///   playlist folder has them a level down.
    /// - Order: within each folder, its files first, then its subfolders; names sort
    ///   naturally (2 before 10). Playback runs straight through in this order.
    public static func make(fromRelativePaths paths: [String]) -> [Chapter] {
        paths
            .map(resolvingICloudPlaceholder)
            .filter { path in
                let parts = path.split(separator: "/")
                guard let last = parts.last else { return false }
                return !parts.dropLast().contains(Substring(NotesDocument.audioFolder))
                    && !parts.contains { $0.hasPrefix(".") }
                    && isAudioFile(String(last))
            }
            .sorted(by: playlistOrder)
            .map(Chapter.init(relativePath:))
    }

    /// Groups consecutive chapters that share a subfolder.
    public static func sections(of chapters: [Chapter]) -> [ChapterSection] {
        var result: [ChapterSection] = []
        var start = 0
        for index in chapters.indices where index == chapters.count - 1
            || chapters[index + 1].section != chapters[index].section {
            result.append(ChapterSection(title: chapters[index].sectionTitle, indices: start..<(index + 1)))
            start = index + 1
        }
        return result
    }

    static func resolvingICloudPlaceholder(_ path: String) -> String {
        var parts = path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        guard let last = parts.last, last.hasPrefix("."), last.hasSuffix(".icloud") else { return path }
        parts[parts.count - 1] = String(last.dropFirst().dropLast(".icloud".count))
        return parts.joined(separator: "/")
    }

    /// Files before subfolders at each level, natural name order otherwise.
    static func playlistOrder(_ lhs: String, _ rhs: String) -> Bool {
        let left = lhs.split(separator: "/").map(String.init)
        let right = rhs.split(separator: "/").map(String.init)
        for index in 0..<min(left.count, right.count) {
            let leftIsFile = index == left.count - 1
            let rightIsFile = index == right.count - 1
            if leftIsFile != rightIsFile { return leftIsFile }
            switch left[index].localizedStandardCompare(right[index]) {
            case .orderedAscending: return true
            case .orderedDescending: return false
            case .orderedSame: continue
            }
        }
        return left.count < right.count
    }
}
