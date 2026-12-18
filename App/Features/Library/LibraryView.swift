import PlayerCore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The list of folders added as playlists.
struct LibraryView: View {
    @Environment(\.modelContext) var modelContext
    @Environment(AudioPlayer.self) var player
    @Environment(NotesStore.self) private var notes
    @Environment(ConnectorSync.self) private var connector
    @Query(sort: \PlaylistRecord.addedAt, order: .reverse) private var newestFirst: [PlaylistRecord]
    /// The library's order: playlists added since it was last sorted on top, newest first, then the sorted ones.
    var playlists: [PlaylistRecord] { PlaylistRecord.libraryOrder(newestFirst) }

    @State var isPickingFolder = false
    /// What the add picker accepts. On a Mac the picker is the Mac's open panel: when it also takes
    /// audio files, clicking a folder opens it and only files can be chosen. So on a Mac, "Folder"
    /// asks for folders only (then a folder can be chosen) and "Audio files" for files.
    @State var pickerTypes = LibraryView.folderOrAudio
    static let folderOrAudio: [UTType] = [.folder, .audio, .audiovisualContent]
    /// "Add a podcast" is open; `podcastQuery` is what to look up first (a pasted link or a name).
    @State private var isAddingPodcast = false
    @State private var podcastQuery = ""
    /// A folder episodes were just downloaded into, added once "Add a podcast" has closed.
    @State private var downloadedFolder: URL?
    @State private var openPlaylist: PlaylistRecord?
    @State private var editingPlaylist: PlaylistRecord?
    @State private var previewingPlaylist: PlaylistRecord?
    /// "Share with AI…" from a playlist's menu: the AI connector, opened for that playlist.
    @State private var sharingPlaylist: PlaylistRecord?
    /// A chapter picked in a preview, played once the preview has closed.
    @State private var pendingPick: (playlist: PlaylistRecord, pick: ChapterPick)?
    @State private var searchText = ""
    @State var showsStats = false
    @State var showsAppearance = false
    @State var didRestore = false
    @State var errorMessage: String?
    /// The alert's title when it isn't an error, such as a folder without audio.
    @State var errorTitle: String?
    @State private var pendingDelete: PlaylistRecord?
    /// Select mode, for combining playlists.
    @State var isSelecting = false
    @State var selection: Set<PersistentIdentifier> = []
    @State var combineRequest: CombineRequest?
    /// Several folders picked at once, waiting for "6 playlists will be created" to be confirmed.
    @State var batchRequest: BatchAddRequest?
    /// What that sheet confirmed, added once it has closed (opening the player while it slides away can stick).
    @State var confirmedBatch: BatchChoice?
    /// A parent folder whose subfolders are listed in that sheet, kept readable until it closes.
    @State var heldParent: URL?
    /// True while the player is on screen; survives iOS closing the app in the background.
    @AppStorage("playerWasOpen") private var playerWasOpen = false
    @State private var listWidth: CGFloat = 0

    /// The widest the library's rows get; on iPhone the screen is narrower, so nothing changes.
    static let readableWidth: CGFloat = 720

    var body: some View {
        NavigationStack {
            List(selection: $selection) {
                Section {
                    ForEach(playlists) { playlist in
                        PlaylistRow(playlist: playlist, open: { open(playlist) },
                                    edit: { editingPlaylist = playlist }, preview: { previewingPlaylist = playlist },
                                    share: { sharingPlaylist = playlist },
                                    combineWith: { combine(playlist, with: $0) },
                                    remove: { pendingDelete = playlist })
                    }
                    .onDelete(perform: delete)
                    // Select mode is for combining: no delete buttons beside the tick circles.
                    .deleteDisabled(isSelecting)
                } footer: {
                    if !playlists.isEmpty { LibraryVersionFooter() }
                }
            }
            .scrollContentBackground(.hidden)
            // iPad and Mac windows: rows keep a readable width in the middle instead of stretching.
            .modifier(ReadableWidth(width: listWidth))
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { listWidth = $0 }
            .background { Theme.background }
            // Pull down: pick up topics your AI saved (Lectern also does this each time it opens).
            .refreshable { await connector.syncAll(context: modelContext, player: player) }
            .overlay {
                if playlists.isEmpty {
                    LibraryWelcome(addFolder: { pick(Self.isOnMac ? [.folder] : Self.folderOrAudio) },
                                   findPodcast: { findPodcast("") })
                }
            }
            .overlay {
                if !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                    LibrarySearchResults(query: searchText, playlists: playlists, openPlaylist: open,
                                         playEpisode: { playlist, id, seconds in
                                             open(playlist)
                                             _ = player.jump(toChapterID: id, at: seconds)
                                         },
                                         findPodcast: findPodcast)
                }
            }
            .searchable(text: $searchText, prompt: "Search, or paste a podcast link")
            .textInputAutocapitalization(.never)
            .onSubmit(of: .search) {
                if case .search = PodcastLink.classify(searchText) { return }
                findPodcast(searchText)
            }
            .task(id: searchText) {
                // A pasted podcast link opens "Add a podcast" on it. Waiting for a short pause means
                // a link that is being typed isn't opened half-written.
                guard searchText.contains("://"), PodcastLink.classify(searchText) != .empty else { return }
                try? await Task.sleep(for: .milliseconds(700))
                if !Task.isCancelled { findPodcast(searchText) }
            }
            .safeAreaInset(edge: .bottom) {
                if let playing = nowPlayingRecord {
                    MiniPlayer { open(playing) }
                        .frame(maxWidth: Self.readableWidth)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                }
            }
            .navigationTitle("Playlists")
            .confirmationDialog("Remove \(pendingDelete?.name ?? "playlist")?", isPresented: Binding(
                get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }
            ), titleVisibility: .visible) {
                Button("Remove from Lectern", role: .destructive) {
                    if let pendingDelete { modelContext.delete(pendingDelete) }
                    try? modelContext.save()
                    pendingDelete = nil
                }
            } message: {
                Text("Your progress in it is lost. The audio files and notes stay where they are.")
            }
            .modifier(LibraryCombining(playlists: playlists, isSelecting: $isSelecting, selection: $selection,
                                       request: $combineRequest, didCombine: didCombine))
            .toolbar {
                if !isSelecting { mainToolbar }
            }
            .fileImporter(isPresented: $isPickingFolder, allowedContentTypes: pickerTypes,
                          allowsMultipleSelection: true) { result in
                addPicked(result)
            }
            .sheet(item: $batchRequest, onDismiss: addConfirmedBatch) { request in
                AddFoldersSheet(request: request) { choice in
                    confirmedBatch = choice
                    batchRequest = nil
                }
            }
            .task {
                await setUpForUITests()
                // Back where you were: if iOS closed the app while the player was open, reopen it
                // on the last playlist, paused at the saved chapter and position.
                // Only at launch: .task runs again each time the list reappears, and reopening
                // during the pop back from the player left the navigation stuck.
                if !UITestSupport.isActive, !didRestore, playerWasOpen, openPlaylist == nil,
                   let last = playlists.filter({ $0.lastPlayedAt != nil })
                       .max(by: { ($0.lastPlayedAt ?? .distantPast) < ($1.lastPlayedAt ?? .distantPast) }) {
                    open(last)
                }
                didRestore = true
            }
            .onChange(of: QuickActions.shared.recordNoteRequested, initial: true) {
                // The note shortcut: open the playlist last listened to; the player starts the note.
                guard QuickActions.shared.recordNoteRequested, openPlaylist == nil else { return }
                let recent = nowPlayingRecord
                    ?? playlists.max { ($0.lastPlayedAt ?? $0.addedAt) < ($1.lastPlayedAt ?? $1.addedAt) }
                if let recent { open(recent) } else { QuickActions.shared.recordNoteRequested = false }
            }
            // "Open in Lectern" from Files, Mail or the share sheet.
            .onOpenURL { url in
                guard url.isFileURL else { return }
                add(url)
                if url.path.contains("/Documents/Inbox/") { try? FileManager.default.removeItem(at: url) }
            }
            .navigationDestination(isPresented: $showsStats) { ExtrasGate(extra: .stats) { StatsView() } }
            .navigationDestination(isPresented: $showsAppearance) { ExtrasGate(extra: .themes) { AppearanceView() } }
            .sheet(item: $sharingPlaylist) { playlist in
                NavigationStack { AIConnectorView(from: playlist) }
            }
            .modifier(MissingTranscriptsPrompt(isActive: sharingPlaylist == nil))
            .sheet(isPresented: $isAddingPodcast, onDismiss: addDownloadedFolder) {
                AddPodcastView(initialQuery: podcastQuery) { folder in
                    downloadedFolder = folder
                    isAddingPodcast = false
                }
            }
            .sheet(item: $previewingPlaylist, onDismiss: playPendingPick) { playlist in
                ChapterListView(playlist: playlist) { pendingPick = (playlist, $0) }
            }
            .sheet(item: $editingPlaylist) { playlist in
                PlaylistEditView(playlist: playlist) { reloadIfLoaded(playlist, edit: $0) }
            }
            .navigationDestination(item: $openPlaylist) { playlist in
                PlayerView(playlist: playlist)
            }
            .alert(errorTitle ?? "Something went wrong", isPresented: .constant(errorMessage != nil)) {
                Button("OK") { errorMessage = nil; errorTitle = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    /// Opens "Add a podcast", looking up `query` first when there is one.
    func findPodcast(_ query: String) {
        podcastQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        searchText = ""
        isAddingPodcast = true
    }

    /// After a podcast download: opens its playlist, adding it first if the folder is new.
    /// A playlist that is loaded picks up the new episodes and stays on the episode it was on.
    private func addDownloadedFolder() {
        guard let folder = downloadedFolder else { return }
        downloadedFolder = nil
        let path = folder.resolvingSymlinksInPath().standardizedFileURL.path
        guard let existing = playlists.first(where: { $0.allBookmarks.contains { PlaylistRow.path(of: $0) == path } })
        else {
            add(folder)
            return
        }
        if player.playlistName == existing.name, !player.chapters.isEmpty {
            let wasPlaying = player.isPlaying
            let currentID = player.currentChapter?.id
            do {
                let folders = try existing.openFolders()
                let chapters = try existing.arrangedChapters(in: folders)
                folders.stopAccessing()
                if let index = chapters.firstIndex(where: { $0.chapter.id == currentID }) {
                    existing.currentChapterIndex = index
                }
                try load(existing, at: existing.currentChapterIndex, position: player.currentTime)
                if wasPlaying { player.play() }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        open(existing)
    }

    func open(_ playlist: PlaylistRecord) {
        do {
            if player.playlistName != playlist.name || player.chapters.isEmpty {
                try load(playlist, at: playlist.currentChapterIndex, position: playlist.positionSeconds)
            }
            playlist.chapterCount = player.chapters.count
            openPlaylist = playlist
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Reads the playlist's folder, applies its own order and removals, and loads it paused.
    func load(_ playlist: PlaylistRecord, at index: Int, position: TimeInterval) throws {
        let folders = try playlist.openFolders()
        let chapters = try playlist.arrangedChapters(in: folders)
        player.load(name: playlist.name, folders: folders, chapters: chapters,
                    startIndex: min(index, max(chapters.count - 1, 0)), position: position,
                    artwork: playlist.artwork)
        notes.load(folders: folders, chapters: chapters.map(\.chapter))
        // iOS can free up space by removing downloaded iCloud files; fetch them again on open.
        if playlist.keepDownloaded { chapters.forEach { FolderAccess.prefetch($0.url) } }
    }

    /// After an edit, picks up the new episodes, order and name in the player. The editor has
    /// already pointed `currentChapterIndex` at the same episode when it is still there.
    private func reloadIfLoaded(_ playlist: PlaylistRecord, edit: PlaylistEditView.Result) {
        guard !player.chapters.isEmpty, player.playlistName == edit.previousName else { return }
        let wasPlaying = player.isPlaying
        do {
            try load(playlist, at: playlist.currentChapterIndex,
                     position: edit.keptCurrentEpisode ? player.currentTime : 0)
            if wasPlaying { player.play() }
            playlist.chapterCount = player.chapters.count
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Opens the player on the playlist a preview was for, and plays what was picked there.
    private func playPendingPick() {
        guard let pending = pendingPick else { return }
        pendingPick = nil
        open(pending.playlist)
        guard player.playlistName == pending.playlist.name else { return }  // the folder could not be read
        player.play(pending.pick, in: pending.playlist)
    }

    /// The playlist loaded in the player, for the mini player.
    private var nowPlayingRecord: PlaylistRecord? {
        guard !player.chapters.isEmpty else { return nil }
        return playlists.first { $0.name == player.playlistName }
    }

    /// Swipe to delete asks first: the playlist's place and progress go, the files stay.
    private func delete(at offsets: IndexSet) {
        pendingDelete = offsets.first.map { playlists[$0] }
    }
}

/// The chapter that is loaded, shown under the library; tap to open the player.
private struct MiniPlayer: View {
    @Environment(AudioPlayer.self) private var player
    let open: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: open) {
                HStack(spacing: 10) {
                    PlaylistArtworkTile(image: player.currentChapter.flatMap { player.artworkImage(for: $0) },
                                        cornerRadius: 8)
                        .frame(width: 36, height: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.currentChapter?.chapter.displayTitle ?? "")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.ink)
                        Text(player.playlistName)
                            .font(.caption)
                            .foregroundStyle(Theme.inkSubtle)
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Now playing: \(player.currentChapter?.chapter.displayTitle ?? "")")
            Button(player.isPlaying ? "Pause" : "Play",
                   systemImage: player.isPlaying ? "pause.fill" : "play.fill") {
                player.togglePlayPause()
            }
            .labelStyle(.iconOnly)
            .font(.title3)
            .foregroundStyle(Theme.ink)
            .frame(width: 44, height: 44)
        }
        .padding(.leading, 8)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.panel))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.hairline, lineWidth: 1))
    }
}

/// Side margins that keep a list at `LibraryView.readableWidth` in a wider window. Narrower
/// windows (every iPhone) keep the list's own margins untouched.
private struct ReadableWidth: ViewModifier {
    let width: CGFloat

    func body(content: Content) -> some View {
        let margin = (width - LibraryView.readableWidth) / 2
        if margin > 20 {
            content.contentMargins(.horizontal, margin, for: .scrollContent)
        } else {
            content
        }
    }
}
