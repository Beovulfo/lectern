import PlayerCore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The list of folders added as playlists.
struct LibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AudioPlayer.self) private var player
    @Environment(NotesStore.self) private var notes
    @Query(sort: \PlaylistRecord.addedAt, order: .reverse) private var playlists: [PlaylistRecord]

    @State private var isPickingFolder = false
    /// "Add a podcast" is open; `podcastQuery` is what to look up first (a pasted link or a name).
    @State private var isAddingPodcast = false
    @State private var podcastQuery = ""
    /// A folder episodes were just downloaded into, added once "Add a podcast" has closed.
    @State private var downloadedFolder: URL?
    @State private var openPlaylist: PlaylistRecord?
    @State private var editingPlaylist: PlaylistRecord?
    @State private var previewingPlaylist: PlaylistRecord?
    /// A chapter picked in a preview, played once the preview has closed.
    @State private var pendingPick: (playlist: PlaylistRecord, pick: ChapterPick)?
    @State private var searchText = ""
    @State private var showsStats = false
    @State private var showsAppearance = false
    @State private var didRestore = false
    @State private var errorMessage: String?
    @State private var pendingDelete: PlaylistRecord?
    /// True while the player is on screen; survives iOS closing the app in the background.
    @AppStorage("playerWasOpen") private var playerWasOpen = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(playlists) { playlist in
                        Button {
                            open(playlist)
                        } label: {
                            PlaylistCard(playlist: playlist)
                        }
                        .listRowBackground(Theme.panel)
                        .contextMenu {
                            Button("Preview chapters", systemImage: "checklist") { previewingPlaylist = playlist }
                            Button("Edit playlist", systemImage: "list.bullet.indent") { editingPlaylist = playlist }
                        }
                        .swipeActions(edge: .leading) {
                            Button("Edit", systemImage: "list.bullet.indent") { editingPlaylist = playlist }
                                .tint(Theme.hairline)
                            Button("Preview", systemImage: "checklist") { previewingPlaylist = playlist }
                                .tint(Theme.accent)
                        }
                    }
                    .onDelete(perform: delete)
                } footer: {
                    if !playlists.isEmpty {
                        Text(AppVersion.displayString)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(Theme.inkSubtle)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 12)
                            .accessibilityLabel("Lectern version \(AppVersion.marketing), build \(AppVersion.build)")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background { Theme.background }
            .overlay {
                if playlists.isEmpty {
                    ContentUnavailableView {
                        Label("Welcome to Lectern", systemImage: "folder.badge.plus")
                    } description: {
                        Text("""
                        Add a folder of lectures or an audiobook from your iPhone or iCloud Drive: \
                        each file becomes a chapter. A single audio file works too, or open one \
                        in Lectern from Files or Mail. Or find a podcast and download its episodes.

                        While you listen, tap the mic to record a note or the bookmark to mark a moment.
                        """)
                    } actions: {
                        Button("Add folder or file") { isPickingFolder = true }
                            .buttonStyle(.borderedProminent)
                            .foregroundStyle(Theme.canvas)
                        Button("Find a podcast") { findPodcast("") }
                            .foregroundStyle(Theme.accent)
                    }
                }
            }
            .overlay {
                if !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                    LibrarySearchResults(query: searchText, playlists: playlists, openPlaylist: open,
                                         playEpisode: { playlist, id in
                                             open(playlist)
                                             _ = player.jump(toChapterID: id, at: 0)
                                         },
                                         findPodcast: findPodcast)
                }
            }
            .searchable(text: $searchText, prompt: "Playlists, episodes or a podcast link")
            .onSubmit(of: .search) {
                if case .search = PodcastLink.classify(searchText) { return }
                findPodcast(searchText)
            }
            .onChange(of: searchText) { _, text in
                // A pasted podcast link opens "Add a podcast" on it straight away.
                if text.contains("://"), PodcastLink.classify(text) != .empty { findPodcast(text) }
            }
            .safeAreaInset(edge: .bottom) {
                if let playing = nowPlayingRecord {
                    MiniPlayer { open(playing) }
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
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Appearance", systemImage: "paintpalette") { showsAppearance = true }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    // Plain buttons and navigationDestination: a NavigationLink in the toolbar
                    // sometimes ignores taps next to navigationDestination(item:).
                    Button("Listening stats", systemImage: "chart.line.uptrend.xyaxis") { showsStats = true }
                    Menu("Add", systemImage: "plus") {
                        Button("Folder or file", systemImage: "folder.badge.plus") { isPickingFolder = true }
                        Button("Podcast or link", systemImage: "antenna.radiowaves.left.and.right") { findPodcast("") }
                    }
                }
            }
            .fileImporter(isPresented: $isPickingFolder, allowedContentTypes: [.folder, .audio, .audiovisualContent]) { result in
                addFolder(result)
            }
            .task {
                if UITestSupport.isActive, playlists.isEmpty, let record = UITestSupport.makeSamplePlaylist() {
                    modelContext.insert(record)
                }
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
            .alert("Something went wrong", isPresented: .constant(errorMessage != nil)) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func addFolder(_ result: Result<URL, Error>) {
        do {
            add(try result.get())
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Adds a folder in place, or copies a single audio file in as a one-episode playlist.
    private func add(_ picked: URL) {
        do {
            let isFolder = picked.hasDirectoryPath
            if isFolder {
                // The same folder picked again: open its playlist instead of listing it twice.
                let pickedPath = picked.resolvingSymlinksInPath().standardizedFileURL.path
                if let existing = playlists.first(where: { Self.path(of: $0.bookmarkData) == pickedPath }) {
                    open(existing)
                    return
                }
                let didStart = picked.startAccessingSecurityScopedResource()
                defer { if didStart { picked.stopAccessingSecurityScopedResource() } }
                if try FolderAccess.chapters(in: picked).isEmpty {
                    errorMessage = "“\(picked.lastPathComponent)” has no audio files. Pick a folder with MP3, M4A or other audio."
                    return
                }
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

    /// Where a saved folder bookmark points, without starting access to it.
    private static func path(of bookmark: Data) -> String? {
        var isStale = false
        return (try? URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &isStale))
            .map { $0.resolvingSymlinksInPath().standardizedFileURL.path }
    }

    /// Opens "Add a podcast", looking up `query` first when there is one.
    private func findPodcast(_ query: String) {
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
        guard let existing = playlists.first(where: { Self.path(of: $0.bookmarkData) == path }) else {
            add(folder)
            return
        }
        if player.playlistName == existing.name, !player.chapters.isEmpty {
            let wasPlaying = player.isPlaying
            let currentID = player.currentChapter?.id
            do {
                let folder = try FolderAccess.openFolder(bookmark: existing.bookmarkData)
                let chapters = try existing.arrangedChapters(in: folder)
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

    private func open(_ playlist: PlaylistRecord) {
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
    private func load(_ playlist: PlaylistRecord, at index: Int, position: TimeInterval) throws {
        let folder = try FolderAccess.openFolder(bookmark: playlist.bookmarkData)
        let chapters = try playlist.arrangedChapters(in: folder)
        player.load(name: playlist.name, folder: folder, chapters: chapters,
                    startIndex: min(index, max(chapters.count - 1, 0)), position: position)
        notes.load(folder: folder, chapters: chapters.map(\.chapter))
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

/// One playlist in the library: name, where you are, and how much is listened.
private struct PlaylistCard: View {
    let playlist: PlaylistRecord

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(playlist.name)
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                Text(caption)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSubtle)
                if playlist.chapterCount > 1 {
                    let listened = playlist.listenedCount
                    HStack(spacing: 10) {
                        ListenedBar(value: Double(listened), total: Double(playlist.chapterCount))
                        Text("\(listened) of \(playlist.chapterCount) listened")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(listened == playlist.chapterCount ? Theme.accent : Theme.inkSubtle)
                            .fixedSize()
                    }
                    .padding(.top, 2)
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.inkSubtle)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())  // the whole card opens the playlist, not just the text
    }

    /// "Chapter 2 of 3 · Part 1"; the count and section appear once the playlist has been opened.
    private var caption: String {
        if playlist.chapterCount == 1 {
            return playlist.listenedCount == 1 ? "Single episode · Listened" : "Single episode"
        }
        var text = "Chapter \(playlist.currentChapterIndex + 1)"
        if playlist.chapterCount > 0 { text += " of \(playlist.chapterCount)" }
        if let section = playlist.currentSectionTitle { text += " · \(section)" }
        return text
    }
}

/// The chapter that is loaded, shown under the library; tap to open the player.
private struct MiniPlayer: View {
    @Environment(AudioPlayer.self) private var player
    let open: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: open) {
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
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.panel))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.hairline, lineWidth: 1))
    }
}
