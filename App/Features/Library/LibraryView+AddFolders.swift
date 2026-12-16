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
}
