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
    @State private var openPlaylist: PlaylistRecord?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                ForEach(playlists) { playlist in
                    Button {
                        open(playlist)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(playlist.name)
                                .font(.headline)
                                .foregroundStyle(Theme.ink)
                            Text("Chapter \(playlist.currentChapterIndex + 1)")
                                .font(.subheadline)
                                .foregroundStyle(Theme.inkSubtle)
                        }
                    }
                    .listRowBackground(Theme.panel)
                }
                .onDelete(perform: delete)
            }
            .scrollContentBackground(.hidden)
            .background { Theme.background }
            .overlay {
                if playlists.isEmpty {
                    ContentUnavailableView {
                        Label("No playlists yet", systemImage: "folder.badge.plus")
                    } description: {
                        Text("Add a folder of audio files from your iPhone or iCloud Drive. Each file becomes a chapter.")
                    } actions: {
                        Button("Add folder") { isPickingFolder = true }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle("Playlists")
            .toolbar {
                Button("Add folder", systemImage: "plus") { isPickingFolder = true }
            }
            .fileImporter(isPresented: $isPickingFolder, allowedContentTypes: [.folder]) { result in
                addFolder(result)
            }
            .task {
                if UITestSupport.isActive, playlists.isEmpty, let record = UITestSupport.makeSamplePlaylist() {
                    modelContext.insert(record)
                }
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
            let url = try result.get()
            let bookmark = try FolderAccess.makeBookmark(for: url)
            let record = PlaylistRecord(name: url.lastPathComponent, bookmarkData: bookmark)
            modelContext.insert(record)
            open(record)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func open(_ playlist: PlaylistRecord) {
        do {
            if player.playlistName != playlist.name || player.chapters.isEmpty {
                let folder = try FolderAccess.openFolder(bookmark: playlist.bookmarkData)
                let chapters = try FolderAccess.chapters(in: folder)
                player.load(name: playlist.name, folder: folder, chapters: chapters,
                            startIndex: playlist.currentChapterIndex,
                            position: playlist.positionSeconds)
                notes.load(folder: folder, chapters: chapters.map(\.chapter))
            }
            openPlaylist = playlist
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets { modelContext.delete(playlists[index]) }
    }
}
