import PlayerCore
import SwiftData
import SwiftUI
import UIKit

/// Adding several folders at once: one playlist per folder, or one merged playlist.
extension LibraryView {
    /// Every folder already in the library, combined playlists' folders included, as standard paths.
    var libraryFolderPaths: Set<String> {
        Set(playlists.flatMap(\.allBookmarks).compactMap(PlaylistRow.path(of:)))
    }

    /// One pick is added straight away, as before; several open the sheet that says what will happen.
    func addPicked(_ result: Result<[URL], Error>) {
        do {
            let urls = try result.get()
            if urls.count == 1, let url = urls.first {
                add(url)
            } else if urls.count > 1 {
                batchRequest = BatchAddRequest(urls: urls, existingPaths: libraryFolderPaths,
                                               existingNames: playlists.map(\.name))
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Runs once the sheet has closed, confirmed or cancelled, and lets go of the parent folder.
    func addConfirmedBatch() {
        defer {
            heldParent?.stopAccessingSecurityScopedResource()
            heldParent = nil
        }
        guard let batch = confirmedBatch else { return }
        confirmedBatch = nil
        if let parent = batch.wholeParent {
            addFolder(parent, named: BatchAdd.uniqueNames([batch.mergedName ?? parent.lastPathComponent],
                                                          existing: playlists.map(\.name))[0])
        } else {
            addBatch(batch.picks, mergedName: batch.mergedName)
        }
    }

    /// The Files picker can't tick several folders, so a folder whose audio is all in two or more
    /// subfolders ("Courses", a folder per course) lists them in the sheet: one playlist each, or merged.
    /// Returns false when the folder should simply become one playlist.
    private func offerSubfolders(of folder: URL, chapterPaths: [String]) -> Bool {
        guard BatchAdd.offersSubfolders(ofChapterPaths: chapterPaths) else { return false }
        let subfolders = BatchAdd.subfolders(ofChapterPaths: chapterPaths).folders
        // Keep the parent readable while the sheet is open: the subfolders are reached through it.
        if folder.startAccessingSecurityScopedResource() { heldParent = folder }
        batchRequest = BatchAddRequest(
            urls: subfolders.map { folder.appending(path: $0.name, directoryHint: .isDirectory) },
            existingPaths: libraryFolderPaths, existingNames: playlists.map(\.name), parent: folder)
        return true
    }

    /// Adds one folder as one playlist (its subfolders as sections) and opens it.
    private func addFolder(_ folder: URL, named name: String) {
        do {
            let record = PlaylistRecord(name: name, bookmarkData: try FolderAccess.makeBookmark(for: folder))
            modelContext.insert(record)
            try? modelContext.save()
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            open(record)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Adds a folder in place, or copies a single audio file in as a one-episode playlist.
    func add(_ picked: URL) {
        do {
            let isFolder = picked.hasDirectoryPath
            if isFolder {
                // The same folder picked again: open its playlist instead of listing it twice.
                let pickedPath = picked.resolvingSymlinksInPath().standardizedFileURL.path
                if let existing = playlists.first(where: { PlaylistRow.path(of: $0.bookmarkData) == pickedPath }) {
                    open(existing)
                    return
                }
                let didStart = picked.startAccessingSecurityScopedResource()
                defer { if didStart { picked.stopAccessingSecurityScopedResource() } }
                let chapterPaths = try FolderAccess.chapters(in: picked).map(\.chapter.relativePath)
                if chapterPaths.isEmpty {
                    errorTitle = "No audio here"
                    errorMessage = "“\(picked.lastPathComponent)” has no audio files. Pick a folder with MP3, M4A or other audio."
                    return
                }
                if offerSubfolders(of: picked, chapterPaths: chapterPaths) { return }
            }
            let url = isFolder ? picked : try AudioFileImport.importFile(at: picked)
            let bookmark = try FolderAccess.makeBookmark(for: url)
            let name = isFolder ? url.lastPathComponent : picked.deletingPathExtension().lastPathComponent
            let record = PlaylistRecord(name: name, bookmarkData: bookmark)
            modelContext.insert(record)
            try? modelContext.save()  // write now: iOS may close the app before SwiftData autosaves
            open(record)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Adds the confirmed picks, in the order picked, the first one at the top of the library.
    /// With `mergedName`, they become sections of one playlist (the same as Combine playlists),
    /// which then opens; otherwise the library shows the new playlists.
    func addBatch(_ picks: [BatchPick], mergedName: String?) {
        let existingNames = playlists.map(\.name)
        let now = Date.now
        var records: [PlaylistRecord] = []
        var failed: [String] = []
        for pick in picks {
            do {
                let folder = pick.isFolder ? pick.url : try AudioFileImport.importFile(at: pick.url)
                let record = PlaylistRecord(name: pick.name, bookmarkData: try FolderAccess.makeBookmark(for: folder))
                // The library lists the newest first: the first pick gets the latest time, so it's on top.
                record.addedAt = now.addingTimeInterval(-Double(records.count) / 1_000)
                record.chapterCount = pick.episodes
                modelContext.insert(record)
                records.append(record)
            } catch {
                failed.append(pick.name)
            }
        }
        guard let first = records.first else {
            errorMessage = failedMessage(failed)
            return
        }
        if let mergedName, records.count > 1 {
            let name = BatchAdd.uniqueNames([mergedName], existing: existingNames)[0]
            PlaylistCombiner.combine(first, with: Array(records.dropFirst()), name: name, in: modelContext)
            first.addedAt = now
            first.chapterCount = picks.reduce(0) { $0 + $1.episodes }
        }
        try? modelContext.save()  // write now: iOS may close the app before SwiftData autosaves
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        if !failed.isEmpty { errorMessage = failedMessage(failed) }
        if mergedName != nil || records.count == 1 { open(first) }
    }

    private func failedMessage(_ names: [String]) -> String {
        let list = names.map { "“\($0)”" }.formatted(.list(type: .and))
        return "Lectern couldn't add \(list). Try adding \(names.count == 1 ? "it" : "them") again from Files."
    }

    /// UI tests: puts the sample playlist in the library, and for the "Add Folders" tests starts from it
    /// alone and opens the sheet on sample folders.
    func setUpForUITests() async {
        if UITestSupport.isBatchActive || UITestSupport.isParentActive, !didRestore {
            // Each "Add Folders" test starts from the sample alone, not what the last one added.
            for record in (try? modelContext.fetch(FetchDescriptor<PlaylistRecord>())) ?? [] {
                modelContext.delete(record)
            }
            try? modelContext.save()
        }
        if UITestSupport.isActive, ((try? modelContext.fetchCount(FetchDescriptor<PlaylistRecord>())) ?? 0) == 0,
           let record = UITestSupport.makeSamplePlaylist() {
            modelContext.insert(record)
        }
        if UITestSupport.isBatchActive, batchRequest == nil, !didRestore {
            // Read the library from the context, which includes the sample just inserted:
            // the @Query list can lag behind it on a slow machine (CI).
            let library = (try? modelContext.fetch(FetchDescriptor<PlaylistRecord>())) ?? playlists
            batchRequest = BatchAddRequest(
                urls: UITestSupport.makeSampleFolders(),
                existingPaths: Set(library.flatMap(\.allBookmarks).compactMap(PlaylistRow.path(of:))),
                existingNames: library.map(\.name))
        }
        if UITestSupport.isParentActive, batchRequest == nil, !didRestore,
           let course = UITestSupport.makeSampleFolders().first {
            try? await Task.sleep(for: .milliseconds(400))
            add(course.deletingLastPathComponent())
        }
    }
}
