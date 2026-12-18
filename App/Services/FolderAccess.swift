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
        // Folders inside the app's own container need no security scope, so a false result is fine.
        let didStart = url.startAccessingSecurityScopedResource()
        defer { if didStart { url.stopAccessingSecurityScopedResource() } }
        // On a Mac the bookmark is security-scoped, and a minimal bookmark can't be: making one fails
        // with "The file … couldn't be opened".
        let options: URL.BookmarkCreationOptions = ProcessInfo.processInfo.isiOSAppOnMac ? [] : .minimalBookmark
        return try url.bookmarkData(options: options, includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    /// Resolves a saved bookmark and starts access. Call `stopAccessingSecurityScopedResource()` when done.
    static func openFolder(bookmark: Data) throws -> URL {
        var isStale = false
        let url = try? URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &isStale)
        if let url {
            _ = url.startAccessingSecurityScopedResource()
            if (try? url.checkResourceIsReachable()) == true { return url }
        }
        if let imported = AudioFileImport.relocated(bookmark: bookmark) { return imported }
        throw AccessError.permissionDenied
    }

    /// Lists the audio files in the folder and all its subfolders as ordered chapters, with their file URLs.
    static func chapters(in folder: URL) throws -> [(chapter: Chapter, url: URL)] {
        let coordinator = NSFileCoordinator()
        var coordinationError: NSError?
        var paths: [String] = []
        var listingError: Error?
        coordinator.coordinate(readingItemAt: folder, options: [], error: &coordinationError) { readURL in
            do {
                paths = try FileManager.default.subpathsOfDirectory(atPath: readURL.path)
            } catch {
                listingError = error
            }
        }
        if let error = coordinationError ?? listingError { throw error }

        return ChapterList.make(fromRelativePaths: paths).map { chapter in
            (chapter, folder.appending(path: chapter.relativePath))
        }
    }

    /// Waits until an iCloud file is on the iPhone (a coordinated read downloads it first), for work
    /// that reads the whole file, such as transcribing. Returns at once for local files.
    static func download(_ url: URL) async {
        await Task.detached(priority: .utility) {
            var error: NSError?
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &error) { _ in }
        }.value
    }

    /// Asks iCloud to download a file ahead of playback. Does nothing for local files.
    static func prefetch(_ url: URL) {
        try? FileManager.default.startDownloadingUbiquitousItem(at: url)
    }
}
