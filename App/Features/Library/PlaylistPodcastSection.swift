import PlayerCore
import SwiftUI
import UIKit

/// The podcast tools in a playlist's Edit screen: add a show's episodes (as one more section when
/// it is another show), check a downloaded show for new ones (only when tapped, never in the
/// background), and free space by removing listened episodes that Lectern downloaded itself.
struct PlaylistPodcastSection: View {
    let folders: PlaylistFolders
    let playlist: PlaylistRecord
    let playlistName: String
    /// The episode being listened to: never removed.
    let currentID: String?
    @Binding var episodes: [Chapter]
    @Binding var removed: [Chapter]
    /// "Add a podcast", shown by the Edit screen: a sheet inside a list row can fail to appear.
    @Binding var adding: PodcastTarget?
    @Binding var initialQuery: String
    /// Bumped by the Edit screen after a download, to re-read the folders.
    let downloads: Int

    @State private var shows: [DownloadedShow] = []
    @State private var isConfirmingCleanup = false
    @State private var errorMessage: String?

    var body: some View {
        Section {
            Button {
                open(query: "", showFolder: nil)
            } label: {
                Label("Add from a podcast or link", systemImage: "antenna.radiowaves.left.and.right")
                    .foregroundStyle(Theme.accent)
            }
            ForEach(shows) { show in
                Button {
                    open(query: show.info.feedURL.absoluteString, showFolder: show.folder)
                } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Check for new episodes")
                                .foregroundStyle(Theme.accent)
                            if shows.count > 1 || show.info.title != playlistName {
                                Text(show.info.title)
                                    .font(.caption)
                                    .foregroundStyle(Theme.inkSubtle)
                            }
                        }
                    } icon: {
                        Image(systemName: "arrow.clockwise")
                            .foregroundStyle(Theme.accent)
                    }
                }
                .accessibilityLabel("Check \(show.info.title) for new episodes")
            }
            if !listened.isEmpty {
                Button(role: .destructive) {
                    isConfirmingCleanup = true
                } label: {
                    Label("Remove listened episodes", systemImage: "trash")
                }
            }
        } header: {
            Text("Podcasts")
        } footer: {
            Text(footer)
        }
        .listRowBackground(Theme.panel)
        .task(id: downloads) { pickUpNewEpisodes() }
        .confirmationDialog(cleanupTitle, isPresented: $isConfirmingCleanup, titleVisibility: .visible) {
            Button("Remove \(listened.count == 1 ? "1 episode" : "\(listened.count) episodes")", role: .destructive) {
                removeListened()
            }
        } message: {
            Text("Their audio and transcripts are deleted from this iPhone to free space. Your notes stay. "
                 + "You can download them again from the podcast.")
        }
        .alert("Couldn't remove episodes", isPresented: Binding(
            get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK") {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: - Adding

    private func open(query: String, showFolder: URL?) {
        initialQuery = query
        adding = PodcastTarget(sourceFolders: folders.sources.map(\.folder), name: playlistName, showFolder: showFolder)
    }

    /// Adds episodes just downloaded to the end of the list, in their natural order.
    private func pickUpNewEpisodes() {
        shows = folders.sources.flatMap { Self.shows(in: $0.folder) }
        guard downloads > 0, let all = try? folders.chapters().map(\.chapter) else { return }
        let known = Set((episodes + removed).map(\.id))
        withAnimation { episodes.append(contentsOf: all.filter { !known.contains($0.id) }) }
    }

    /// Downloaded shows in a folder: the folder itself, or a subfolder per show.
    private static func shows(in folder: URL) -> [DownloadedShow] {
        let subfolders = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)) ?? []
        return ([folder] + subfolders.filter(\.hasDirectoryPath)).compactMap { candidate in
            PodcastDownloader.showInfo(in: candidate).map { DownloadedShow(folder: candidate, info: $0) }
        }
    }

    // MARK: - Freeing space

    /// Listened episodes in Lectern's own storage. Files picked in Files or iCloud Drive are never deleted.
    private var listened: [(chapter: Chapter, url: URL)] {
        let finished = Set(playlist.finishedChapterIDs)
        return (episodes + removed).compactMap { chapter in
            guard finished.contains(chapter.id), chapter.id != currentID,
                  let url = folders.url(ofChapterID: chapter.id), AudioFileImport.isLecternOwned(url)
            else { return nil }
            return (chapter, url)
        }
    }

    private var listenedBytes: Int64 {
        listened.reduce(0) { total, item in
            total + Int64((try? item.url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
    }

    private var cleanupTitle: String {
        "Remove \(listened.count) listened episode\(listened.count == 1 ? "" : "s") (\(ByteSize.text(listenedBytes)))?"
    }

    private var footer: String {
        var text = "Another show's episodes are saved on this iPhone and play as their own section."
        if !shows.isEmpty { text += " Lectern checks for new episodes only when you tap." }
        return text
    }

    private func removeListened() {
        let items = listened
        var gone: Set<String> = []
        for item in items {
            do {
                try FileManager.default.removeItem(at: item.url)
                gone.insert(item.chapter.id)
                let base = item.url.deletingPathExtension()
                for ext in ["vtt", "srt"] { try? FileManager.default.removeItem(at: base.appendingPathExtension(ext)) }
            } catch {
                continue
            }
        }
        let failed = items.count - gone.count
        withAnimation {
            episodes.removeAll { gone.contains($0.id) }
            removed.removeAll { gone.contains($0.id) }
        }
        UINotificationFeedbackGenerator().notificationOccurred(failed == 0 ? .success : .warning)
        if failed > 0 { errorMessage = "\(failed) episode\(failed == 1 ? "" : "s") couldn't be deleted." }
    }
}

/// A show Lectern downloaded into one of the playlist's folders.
struct DownloadedShow: Identifiable {
    let folder: URL
    let info: PodcastShowInfo
    var id: URL { folder }
}

extension PodcastTarget: Identifiable {
    var id: String { (showFolder ?? sourceFolders.first)?.path ?? name }
}
