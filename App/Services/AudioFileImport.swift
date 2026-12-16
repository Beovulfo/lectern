import Foundation
import PlayerCore

/// A single audio file becomes a one-episode playlist: Lectern copies it into its own
/// Documents/Imported folder, so its notes and bookmarks have a folder to live in.
/// Folders are read in place; only single files are copied.
enum AudioFileImport {
    /// Copies the file and returns the playlist folder holding the copy.
    static func importFile(at url: URL) throws -> URL {
        let didStart = url.startAccessingSecurityScopedResource()
        defer { if didStart { url.stopAccessingSecurityScopedResource() } }
        let documents = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask,
                                                    appropriateFor: nil, create: true)
        let name = url.deletingPathExtension().lastPathComponent
        var folder = documents.appending(path: "Imported/\(name)", directoryHint: .isDirectory)
        var copy = 2
        while FileManager.default.fileExists(atPath: folder.path) {
            folder = documents.appending(path: "Imported/\(name) \(copy)", directoryHint: .isDirectory)
            copy += 1
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var coordinationError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt: url, options: .forUploading, error: &coordinationError) { readURL in
            do {
                try FileManager.default.copyItem(at: readURL, to: folder.appending(path: url.lastPathComponent))
            } catch {
                copyError = error
            }
        }
        if let error = coordinationError ?? copyError {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
        return folder
    }

    /// The folder in Lectern's own storage for a podcast's downloaded episodes, named after the show.
    /// Downloading more episodes of the same show later adds them to the same folder and playlist.
    static func podcastFolder(named title: String, create: Bool) throws -> URL {
        let documents = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask,
                                                    appropriateFor: nil, create: true)
        let name = EpisodeFileName.clean(title)
        let folder = documents.appending(path: "Imported/\(name.isEmpty ? "Podcast" : name)", directoryHint: .isDirectory)
        if create { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        return folder
    }

    /// True for folders in Lectern's own storage (imported files and downloaded podcasts). Only
    /// these are ever cleaned up by Lectern; folders picked in Files belong to the user.
    static func isLecternOwned(_ folder: URL) -> Bool {
        guard let documents = try? FileManager.default.url(for: .documentDirectory, in: .userDomainMask,
                                                           appropriateFor: nil, create: false)
        else { return false }
        let root = documents.appending(path: "Imported").resolvingSymlinksInPath().standardizedFileURL.path + "/"
        return folder.resolvingSymlinksInPath().standardizedFileURL.path.hasPrefix(root)
    }

    /// Copies a picked file into a playlist folder, renaming it on a clash, and returns its new name.
    static func addFile(at url: URL, to folder: URL) throws -> String {
        let didStart = url.startAccessingSecurityScopedResource()
        defer { if didStart { url.stopAccessingSecurityScopedResource() } }
        let existing = Set((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
        let name = PlaylistArrangement.uniqueFileName(url.lastPathComponent, existing: existing)
        var coordinationError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt: url, options: .forUploading, error: &coordinationError) { readURL in
            do {
                try FileManager.default.copyItem(at: readURL, to: folder.appending(path: name))
            } catch {
                copyError = error
            }
        }
        if let error = coordinationError ?? copyError { throw error }
        return name
    }

    /// The imported folder a saved bookmark pointed at, found again by name: the app's
    /// container moves when iOS updates the app, which can leave the bookmark stale.
    static func relocated(bookmark: Data) -> URL? {
        guard let values = URL.resourceValues(forKeys: [.nameKey], fromBookmarkData: bookmark),
              let name = values.name,
              let documents = try? FileManager.default.url(for: .documentDirectory, in: .userDomainMask,
                                                           appropriateFor: nil, create: false)
        else { return nil }
        let folder = documents.appending(path: "Imported/\(name)", directoryHint: .isDirectory)
        return FileManager.default.fileExists(atPath: folder.path) ? folder : nil
    }
}
