import PlayerCore
import SwiftUI
import UIKit

/// The podcast tools in a playlist's Edit screen: add another show's episodes, check a downloaded
/// show for new ones (only when tapped, never in the background), and free space by removing
/// listened episodes that Lectern downloaded itself.
struct PlaylistPodcastSection: View {
    let folder: URL
    let playlist: PlaylistRecord
    let playlistName: String
    /// The episode being listened to: never removed.
    let currentID: String?
    @Binding var episodes: [Chapter]
    @Binding var removed: [Chapter]
    /// "Add a podcast", shown by the Edit screen: a sheet inside a list row can fail to appear.
    @Binding var adding: PodcastTarget?
    @Binding var initialQuery: String
    /// Bumped by the Edit screen after a download, to re-read the folder.
    let downloads: Int

    @State private var shows: [PodcastShowInfo] = []
    @State private var isConfirmingCleanup = false
    @State private var errorMessage: String?

    var body: some View {
        Section {
            Button {
                open(query: "", checkingForNew: false)
            } label: {
                Label("Add from a podcast or link", systemImage: "antenna.radiowaves.left.and.right")
                    .foregroundStyle(Theme.accent)
            }
            ForEach(shows, id: \.feedURL) { show in
                Button {
                    open(query: show.feedURL.absoluteString, checkingForNew: true)
                } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Check for new episodes")
                                .foregroundStyle(Theme.accent)
                            if shows.count > 1 || show.title != playlistName {
                                Text(show.title)
                                    .font(.caption)
                                    .foregroundStyle(Theme.inkSubtle)
                            }
                        }
                    } icon: {
                        Image(systemName: "arrow.clockwise")
                            .foregroundStyle(Theme.accent)
                    }
                }
                .accessibilityLabel("Check \(show.title) for new episodes")
            }
            if canClean, !listened.isEmpty {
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

    private func open(query: String, checkingForNew: Bool) {
        initialQuery = query
        adding = PodcastTarget(folder: folder, name: playlistName, checkingForNew: checkingForNew)
    }

    /// Adds episodes just downloaded into the folder to the end of the list, in their natural order.
    private func pickUpNewEpisodes() {
        shows = Self.shows(in: folder)
        guard downloads > 0 else { return }
        guard let all = try? FolderAccess.chapters(in: folder).map(\.chapter) else { return }
        let known = Set((episodes + removed).map(\.id))
        withAnimation { episodes.append(contentsOf: all.filter { !known.contains($0.id) }) }
    }

    /// Downloaded shows in the playlist: in its folder, or in a subfolder per show.
    private static func shows(in folder: URL) -> [PodcastShowInfo] {
        let subfolders = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)) ?? []
        return ([folder] + subfolders.filter(\.hasDirectoryPath)).compactMap(PodcastDownloader.showInfo(in:))
    }

    // MARK: - Freeing space

    /// Only folders in Lectern's own storage: files picked in Files or iCloud Drive are never deleted.
    private var canClean: Bool { AudioFileImport.isLecternOwned(folder) }

    private var listened: [Chapter] {
        let finished = Set(playlist.finishedChapterIDs)
        return (episodes + removed).filter { finished.contains($0.id) && $0.id != currentID }
    }

    private var listenedBytes: Int64 {
        listened.reduce(0) { total, chapter in
            let size = try? folder.appending(path: chapter.relativePath).resourceValues(forKeys: [.fileSizeKey]).fileSize
            return total + Int64(size ?? 0)
        }
    }

    private var cleanupTitle: String {
        "Remove \(listened.count) listened episode\(listened.count == 1 ? "" : "s") (\(ByteSize.text(listenedBytes)))?"
    }

    private var footer: String {
        var text = "Episodes download into this playlist; another show's go into a section named after it."
        if !shows.isEmpty { text += " Lectern checks for new episodes only when you tap." }
        return text
    }

    private func removeListened() {
        let gone = listened
        var failed = 0
        for chapter in gone {
            let audio = folder.appending(path: chapter.relativePath)
            let base = audio.deletingPathExtension()
            do {
                try FileManager.default.removeItem(at: audio)
                for ext in ["vtt", "srt"] { try? FileManager.default.removeItem(at: base.appendingPathExtension(ext)) }
            } catch {
                failed += 1
            }
        }
        let ids = Set(gone.map(\.id)).filter { !FileManager.default.fileExists(atPath: folder.appending(path: $0).path) }
        withAnimation {
            episodes.removeAll { ids.contains($0.id) }
            removed.removeAll { ids.contains($0.id) }
        }
        UINotificationFeedbackGenerator().notificationOccurred(failed == 0 ? .success : .warning)
        if failed > 0 { errorMessage = "\(failed) episode\(failed == 1 ? "" : "s") couldn't be deleted." }
    }
}

extension PodcastTarget: Identifiable {
    var id: String { folder.path + (checkingForNew ? "#new" : "") }
}
