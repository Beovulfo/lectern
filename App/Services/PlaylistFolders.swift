import Foundation
import PlayerCore

/// The folders of an open playlist, with access to each started. Most playlists have one folder;
/// a combined playlist has one per source, and plays each as a section. Files are never moved:
/// a source stays where it is, on the iPhone or in iCloud Drive.
struct PlaylistFolders {
    struct Source {
        /// The section name in front of this source's chapter ids; empty for a one-folder playlist.
        let key: String
        let folder: URL
    }

    let sources: [Source]
    /// Names given to episodes in Lectern, by chapter ID (PlaylistRecord.episodeTitles).
    var titles: [String: String] = [:]

    /// The first source's folder: new files added in Edit go here.
    var primary: URL { sources[0].folder }
    var keys: [String] { sources.map(\.key) }
    var isCombined: Bool { sources.count > 1 }

    /// Every chapter of every source, source by source, with ids that name the source when combined.
    func chapters() throws -> [(chapter: Chapter, url: URL)] {
        let all: [(chapter: Chapter, url: URL)]
        if isCombined {
            all = sources.flatMap { source in
                ((try? FolderAccess.chapters(in: source.folder)) ?? []).map { item in
                    (Chapter(relativePath: PlaylistSources.chapterID(key: source.key, path: item.chapter.relativePath)),
                     item.url)
                }
            }
        } else {
            all = try FolderAccess.chapters(in: primary)
        }
        guard !titles.isEmpty else { return all }
        return all.map { ($0.chapter.named(titles[$0.chapter.id]), $0.url) }
    }

    /// The source folder a chapter is in, and its path there: where its notes and recordings live.
    func location(ofChapterID id: String) -> (folder: URL, path: String)? {
        guard let found = PlaylistSources.locate(id, keys: keys), sources.indices.contains(found.source) else { return nil }
        return (sources[found.source].folder, found.path)
    }

    func url(ofChapterID id: String) -> URL? {
        location(ofChapterID: id).map { $0.folder.appending(path: $0.path) }
    }

    func stopAccessing() {
        sources.forEach { $0.folder.stopAccessingSecurityScopedResource() }
    }
}

extension PlaylistRecord {
    /// The library's order from playlists newest first: those added since it was last sorted stay
    /// on top, then the sorted ones by their place.
    static func libraryOrder(_ newestFirst: [PlaylistRecord]) -> [PlaylistRecord] {
        let unsorted = newestFirst.filter { $0.libraryPosition == nil }
        let sorted = newestFirst.filter { $0.libraryPosition != nil }
            .sorted { ($0.libraryPosition ?? 0) < ($1.libraryPosition ?? 0) }
        return unsorted + sorted
    }

    /// The artwork as the AI connector names it: "automatic", "lectern" or a design's ID.
    var connectorArtwork: String {
        switch artwork {
        case .automatic, .photo: "automatic"
        case .lectern: "lectern"
        case .preset(let preset): preset.id
        }
    }

    /// More than one folder, combined in the library.
    var isCombined: Bool { sourceKeys.count > 1 }

    /// Opens every folder of the playlist. A combined playlist's other folders that can't be read
    /// (removed from iCloud Drive, say) are left out, so the rest still plays.
    func openFolders() throws -> PlaylistFolders {
        let primary = try FolderAccess.openFolder(bookmark: bookmarkData)
        guard isCombined else { return PlaylistFolders(sources: [.init(key: "", folder: primary)], titles: episodeTitles) }
        var sources = [PlaylistFolders.Source(key: sourceKeys[0], folder: primary)]
        for (index, bookmark) in extraBookmarks.enumerated() where index + 1 < sourceKeys.count {
            if let folder = try? FolderAccess.openFolder(bookmark: bookmark) {
                sources.append(.init(key: sourceKeys[index + 1], folder: folder))
            }
        }
        return PlaylistFolders(sources: sources, titles: episodeTitles)
    }

    /// Every folder's bookmark, the first one first.
    var allBookmarks: [Data] { [bookmarkData] + (isCombined ? extraBookmarks : []) }

    /// Listening state as plain data, for combining and splitting.
    var progress: PlaylistProgress {
        get {
            PlaylistProgress(finished: finishedChapterIDs, positions: chapterPositions, fractions: chapterFractions,
                             flagged: flaggedChapterIDs, order: chapterOrder, hidden: hiddenChapters)
        }
        set {
            finishedChapterIDs = newValue.finished
            chapterPositions = newValue.positions
            chapterFractions = newValue.fractions
            flaggedChapterIDs = newValue.flagged
            chapterOrder = newValue.order
            hiddenChapters = newValue.hidden
        }
    }
}
