import Foundation
import PlayerCore

/// Reads playlist folders in place, on the iPhone or in iCloud Drive.
enum FolderAccess {
    enum AccessError: LocalizedError {
        case permissionDenied

        var errorDescription: String? {
            "The app no longer has permission to read this folder. Remove it and add it again."
        }
    }

    /// Creates a bookmark for a folder picked in the Files picker.
    static func makeBookmark(for url: URL) throws -> Data {
        guard url.startAccessingSecurityScopedResource() else { throw AccessError.permissionDenied }
        defer { url.stopAccessingSecurityScopedResource() }
        return try url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    /// Resolves a saved bookmark and starts access. Call `stopAccessingSecurityScopedResource()` when done.
    static func openFolder(bookmark: Data) throws -> URL {
        var isStale = false
        let url = try URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &isStale)
        guard url.startAccessingSecurityScopedResource() else { throw AccessError.permissionDenied }
        return url
    }

    /// Lists the folder's audio files as ordered chapters, with their file URLs.
    static func chapters(in folder: URL) throws -> [(chapter: Chapter, url: URL)] {
        let coordinator = NSFileCoordinator()
        var coordinationError: NSError?
        var names: [String] = []
        var listingError: Error?
        coordinator.coordinate(readingItemAt: folder, options: [], error: &coordinationError) { readURL in
            do {
                names = try FileManager.default.contentsOfDirectory(atPath: readURL.path)
            } catch {
                listingError = error
            }
        }
        if let error = coordinationError ?? listingError { throw error }

        // iCloud placeholders look like ".Name.mp3.icloud" until downloaded.
        let realNames = names.map { name -> String in
            guard name.hasPrefix("."), name.hasSuffix(".icloud") else { return name }
            return String(name.dropFirst().dropLast(".icloud".count))
        }
        return ChapterList.make(fromFileNames: realNames).map { chapter in
            (chapter, folder.appending(path: chapter.fileName))
        }
    }

    /// Asks iCloud to download a file ahead of playback. Does nothing for local files.
    static func prefetch(_ url: URL) {
        try? FileManager.default.startDownloadingUbiquitousItem(at: url)
    }
}
