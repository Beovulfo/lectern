import Foundation
import PlayerCore
import SwiftData

/// Combines playlists into one and splits them again. Only the library changes: every folder stays
/// where it is (on the iPhone or in iCloud Drive), and becomes a section of the combined playlist.
/// Listened marks, resume points, flags, removed episodes and the play order all come along.
@MainActor
enum PlaylistCombiner {
    /// Maps a chapter id from before a change to its id after it; nil when it's no longer in the playlist.
    typealias Rename = (String) -> String?

    /// Puts `others` after `target`'s chapters, in `target`, renamed to `name`. The others leave the library.
    /// Returns how each playlist's chapter ids changed (target first), to follow the episode playing.
    @discardableResult
    static func combine(_ target: PlaylistRecord, with others: [PlaylistRecord], name: String,
                        in context: ModelContext) -> [Rename] {
        let parts = [target] + others
        let renames = apply(parts.map(part(of:)), bookmarks: parts.map(\.allBookmarks), to: target)
        target.name = name
        target.keepDownloaded = parts.contains(where: \.keepDownloaded)
        target.lastPlayedAt = parts.compactMap(\.lastPlayedAt).max()
        others.forEach(context.delete)
        try? context.save()
        return renames
    }

    /// Adds a folder (such as a show just downloaded) to a playlist as one more section.
    @discardableResult
    static func add(folder: URL, named name: String, to playlist: PlaylistRecord) throws -> Rename {
        let bookmark = try FolderAccess.makeBookmark(for: folder)
        let newPart = PlaylistCombine.Part(keys: [""], names: [name], progress: PlaylistProgress(), chapterIDs: [])
        return apply([part(of: playlist), newPart], bookmarks: [playlist.allBookmarks, [bookmark]], to: playlist)[0]
    }

    /// Turns a combined playlist back into one playlist per folder, each with its own progress.
    /// `playlist` keeps the first folder; the others become new playlists, added to the library.
    static func split(_ playlist: PlaylistRecord, in context: ModelContext) {
        guard playlist.isCombined else { return }
        let keys = playlist.sourceKeys
        let bookmarks = playlist.allBookmarks
        let whole = playlist.progress
        let currentID = playlist.chapterIDs.indices.contains(playlist.currentChapterIndex)
            ? playlist.chapterIDs[playlist.currentChapterIndex] : nil
        for (source, key) in keys.enumerated() where source < bookmarks.count {
            let record = source == 0 ? playlist : PlaylistRecord(name: key, bookmarkData: bookmarks[source])
            let progress = PlaylistCombine.split(whole, keys: keys, source: source)
            record.name = key
            record.sourceKeys = []
            record.extraBookmarks = []
            record.progress = progress
            record.chapterIDs = progress.order
            record.chapterCount = progress.order.count
            record.keepDownloaded = playlist.keepDownloaded
            let current = currentID.flatMap { PlaylistSources.locate($0, keys: keys) }
            if let current, current.source == source, let index = progress.order.firstIndex(of: current.path) {
                record.currentChapterIndex = index
            } else if source > 0 || current?.source != 0 {
                record.currentChapterIndex = 0
                record.positionSeconds = 0
            }
            if source > 0 {
                record.lastPlayedAt = nil
                context.insert(record)
            }
        }
        try? context.save()
    }

    // MARK: - Helpers

    private static func part(of playlist: PlaylistRecord) -> PlaylistCombine.Part {
        PlaylistCombine.Part(keys: playlist.isCombined ? playlist.sourceKeys : [""],
                             names: playlist.isCombined ? playlist.sourceKeys : [playlist.name],
                             progress: playlist.progress, chapterIDs: playlist.chapterIDs)
    }

    /// Writes the combination of `parts` into `target`, which is `parts[0]`; one rename per part.
    private static func apply(_ parts: [PlaylistCombine.Part], bookmarks: [[Data]],
                              to target: PlaylistRecord) -> [Rename] {
        let result = PlaylistCombine.combine(parts)
        let allBookmarks = bookmarks.flatMap { $0 }
        target.bookmarkData = allBookmarks[0]
        target.extraBookmarks = Array(allBookmarks.dropFirst())
        target.sourceKeys = result.keys
        target.progress = result.progress
        target.chapterIDs = result.progress.order
        target.chapterCount = result.progress.order.count
        var start = 0
        return parts.map { part in
            let oldKeys = part.keys
            let newKeys = Array(result.keys[start..<(start + oldKeys.count)])
            start += oldKeys.count
            return { id in
                PlaylistSources.locate(id, keys: oldKeys)
                    .map { PlaylistSources.chapterID(key: newKeys[$0.source], path: $0.path) }
            }
        }
    }
}
