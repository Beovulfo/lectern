import SwiftData
import PlayerCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Edit a playlist: rename it, add audio files, drag episodes into any order, remove some.
/// Added files are copied into the playlist's folder, so notes and bookmarks stay next to them.
/// Removing an episode only hides it; the file stays where it is.
struct PlaylistEditView: View {
    /// What changed, for reloading the player if this playlist is playing.
    struct Result {
        let previousName: String
        let keptCurrentEpisode: Bool
    }

    @Environment(AudioPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let playlist: PlaylistRecord
    let onSave: (Result) -> Void

    @State private var name = ""
    @State private var keepDownloaded = false
    @State private var artwork: PlaylistArtwork = .automatic
    /// The cover in the playlist's folder, when it has one.
    @State private var folderCover: UIImage?
    @State private var isPickingArtwork = false
    @State private var episodes: [Chapter] = []
    @State private var removed: [Chapter] = []
    @State private var folders: PlaylistFolders?
    /// A show was added as a section, so the playlist changed even if Edit is cancelled.
    @State private var sourcesChanged = false
    @State private var isPickingFiles = false
    @State private var addingPodcast: PodcastTarget?
    @State private var podcastQuery = ""
    @State private var podcastDownloads = 0
    @State private var isAdding = false
    @State private var errorMessage: String?
    /// The episode being listened to when the editor opened.
    @State private var currentID: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Playlist name", text: $name)
                        .foregroundStyle(Theme.ink)
                        .submitLabel(.done)
                    artworkRow
                    Toggle("Keep downloaded", isOn: $keepDownloaded)
                        .foregroundStyle(Theme.ink)
                        .tint(Theme.accent)
                } footer: {
                    Text("Keeps every episode on this iPhone, so it plays without a connection.")
                }
                .listRowBackground(Theme.panel)

                Section {
                    ForEach(episodes) { chapter in
                        episodeRow(chapter)
                    }
                    .onMove { episodes.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete(perform: remove)

                    Button {
                        isPickingFiles = true
                    } label: {
                        Label(isAdding ? "Adding…" : "Add audio files", systemImage: "plus.circle.fill")
                            .foregroundStyle(Theme.accent)
                    }
                    .disabled(folders == nil || isAdding)
                } header: {
                    Text("\(episodes.count) episodes")
                } footer: {
                    Text(
                        "Drag to reorder. Added files are copied into this playlist's folder; "
                            + "removing an episode keeps its file."
                    )
                }
                .listRowBackground(Theme.panel)

                if let folders, folders.isCombined {
                    PlaylistSourcesSection(keys: folders.keys, split: split)
                }

                if let folders {
                    PlaylistPodcastSection(folders: folders, playlist: playlist, playlistName: name,
                                           currentID: currentID, episodes: $episodes, removed: $removed,
                                           adding: $addingPodcast, initialQuery: $podcastQuery,
                                           downloads: podcastDownloads)
                }

                if !removed.isEmpty {
                    Section("Removed") {
                        ForEach(removed) { chapter in
                            HStack {
                                Text(chapter.displayTitle)
                                    .foregroundStyle(Theme.inkSubtle)
                                    .lineLimit(1)
                                Spacer()
                                Button("Put back", systemImage: "arrow.uturn.backward.circle") { restore(chapter) }
                                    .labelStyle(.iconOnly)
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                    }
                    .listRowBackground(Theme.panel)
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationDestination(isPresented: $isPickingArtwork) {
                ArtworkPickerView(selection: $artwork, folderCover: folderCover)
            }
            .scrollContentBackground(.hidden)
            .background { Theme.background }
            .navigationTitle("Edit playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: cancel)
                }
                .sharedBackgroundVisibility(.hidden)
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || episodes.isEmpty)
                }
                .sharedBackgroundVisibility(.hidden)
            }
            .fileImporter(isPresented: $isPickingFiles, allowedContentTypes: [.audio, .audiovisualContent],
                          allowsMultipleSelection: true) { result in
                addFiles(result)
            }
            .sheet(item: $addingPodcast) { target in
                AddPodcastView(initialQuery: podcastQuery, target: target, onAdded: addShow)
            }
            .alert("Couldn't change the playlist", isPresented: .constant(errorMessage != nil)) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .task { loadEpisodes() }
            .onDisappear { folders?.stopAccessing() }
        }
    }

    private func episodeRow(_ chapter: Chapter) -> some View {
        HStack(spacing: 10) {
            if chapter.id == currentID {
                Image(systemName: "speaker.wave.2.fill")
                    .foregroundStyle(Theme.accent)
                    .font(.caption)
                    .accessibilityLabel("Now playing")
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(chapter.displayTitle)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                if let section = chapter.sectionTitle {
                    Text(section)
                        .font(.caption)
                        .foregroundStyle(Theme.inkSubtle)
                }
            }
        }
    }

    // MARK: Actions

    private func loadEpisodes() {
        guard folders == nil else { return }
        name = playlist.name
        keepDownloaded = playlist.keepDownloaded
        artwork = playlist.artwork
        do {
            let opened = try playlist.openFolders()
            folders = opened
            folderCover = ArtworkImages.cover(in: opened.primary)
            let all = try opened.chapters().map(\.chapter)
            episodes = PlaylistArrangement.arranged(all, order: playlist.chapterOrder, hidden: playlist.hiddenChapters)
            let hidden = Set(playlist.hiddenChapters)
            removed = all.filter { hidden.contains($0.id) }
            if player.playlistName == playlist.name, let current = player.currentChapter {
                currentID = current.id
            } else if episodes.indices.contains(playlist.currentChapterIndex) {
                currentID = episodes[playlist.currentChapterIndex].id
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func remove(at offsets: IndexSet) {
        removed.append(contentsOf: offsets.map { episodes[$0] })
        episodes.remove(atOffsets: offsets)
    }

    private func restore(_ chapter: Chapter) {
        removed.removeAll { $0.id == chapter.id }
        episodes.append(chapter)
    }

    private func addFiles(_ result: Swift.Result<[URL], Error>) {
        guard let folders else { return }
        isAdding = true
        defer { isAdding = false }
        do {
            for url in try result.get() {
                let fileName = try AudioFileImport.addFile(at: url, to: folders.primary)
                if ChapterList.isAudioFile(fileName) {
                    episodes.append(Chapter(relativePath: PlaylistSources.chapterID(key: folders.keys[0], path: fileName)))
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Episodes downloaded from "Add from a podcast or link": a show the playlist doesn't have yet
    /// joins it as one more section, and its episodes appear at the end of the list.
    private func addShow(_ folder: URL) {
        addingPodcast = nil
        guard let current = folders else { return }
        let path = folder.resolvingSymlinksInPath().standardizedFileURL.path
        let known = current.sources.contains { $0.folder.resolvingSymlinksInPath().standardizedFileURL.path == path }
        if !known {
            do {
                let rename = try PlaylistCombiner.add(folder: folder, named: folder.lastPathComponent, to: playlist)
                episodes = episodes.compactMap { rename($0.id).map(Chapter.init(relativePath:)) }
                removed = removed.compactMap { rename($0.id).map(Chapter.init(relativePath:)) }
                currentID = currentID.flatMap(rename)
                sourcesChanged = true
                try? modelContext.save()
                current.stopAccessing()
                folders = try playlist.openFolders()
            } catch {
                errorMessage = error.localizedDescription
                return
            }
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        podcastDownloads += 1
    }

    /// Back to one playlist per folder: this one keeps the first, the others appear in the library.
    private func split() {
        let previousName = playlist.name
        PlaylistCombiner.split(playlist, in: modelContext)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        onSave(Result(previousName: previousName, keptCurrentEpisode: true))
        dismiss()
    }

    private func cancel() {
        // A show added as a section is already part of the playlist: reload it in the player.
        if sourcesChanged { onSave(Result(previousName: playlist.name, keptCurrentEpisode: true)) }
        dismiss()
    }

    private func save() {
        let previousName = playlist.name
        let ids = episodes.map(\.id)
        let kept = currentID.flatMap { ids.firstIndex(of: $0) }
        playlist.name = name.trimmingCharacters(in: .whitespaces)
        playlist.chapterOrder = ids
        playlist.hiddenChapters = removed.map(\.id)
        if let kept {
            playlist.currentChapterIndex = kept
        } else {
            playlist.currentChapterIndex = min(playlist.currentChapterIndex, max(ids.count - 1, 0))
            playlist.positionSeconds = 0
        }
        playlist.chapterCount = ids.count
        playlist.chapterIDs = ids
        playlist.keepDownloaded = keepDownloaded
        playlist.artwork = artwork
        if keepDownloaded, let folders {
            for chapter in episodes { folders.url(ofChapterID: chapter.id).map(FolderAccess.prefetch) }
        }
        // Saved now rather than at the next autosave, so edits survive the app being closed right away.
        try? modelContext.save()
        onSave(Result(previousName: previousName, keptCurrentEpisode: kept != nil))
        dismiss()
    }
}

extension PlaylistEditView {
    /// Opens the artwork picker. A button, not a NavigationLink: the list is always in edit mode,
    /// which disables links.
    private var artworkRow: some View {
        Button {
            isPickingArtwork = true
        } label: {
            HStack(spacing: 12) {
                artworkTile
                    .frame(width: 36, height: 36)
                Text("Artwork")
                    .foregroundStyle(Theme.ink)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.inkSubtle)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// A small preview of the chosen artwork.
    @ViewBuilder private var artworkTile: some View {
        switch artwork {
        case .automatic: PlaylistArtworkTile(image: folderCover)
        case .lectern: BrandTile()
        case .preset(let preset): ArtworkPresetView(preset: preset, cornerRadius: 8)
        case .photo(let data): PlaylistArtworkTile(image: UIImage(data: data))
        }
    }
}
