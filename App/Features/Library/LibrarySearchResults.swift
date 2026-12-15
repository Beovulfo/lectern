import PlayerCore
import SwiftUI

/// Search results over the library: matching playlists, then matching episodes in any playlist.
struct LibrarySearchResults: View {
    let query: String
    let playlists: [PlaylistRecord]
    let openPlaylist: (PlaylistRecord) -> Void
    let playEpisode: (PlaylistRecord, String) -> Void

    @State private var index: [LibrarySearch.Episode] = []

    private var matchingPlaylists: [PlaylistRecord] {
        playlists.filter { LibrarySearch.matches(query, $0.name) }
    }

    private var matchingEpisodes: [LibrarySearch.Episode] {
        Array(LibrarySearch.episodes(matching: query, in: index).prefix(100))
    }

    var body: some View {
        List {
            if !matchingPlaylists.isEmpty {
                Section("Playlists") {
                    ForEach(matchingPlaylists) { playlist in
                        Button { openPlaylist(playlist) } label: {
                            Label(playlist.name, systemImage: "folder")
                                .foregroundStyle(Theme.ink)
                        }
                    }
                }
                .listRowBackground(Theme.panel)
            }
            if !matchingEpisodes.isEmpty {
                Section("Episodes") {
                    ForEach(matchingEpisodes, id: \.self) { episode in
                        Button {
                            if let playlist = playlists.first(where: { $0.name == episode.playlist }) {
                                playEpisode(playlist, episode.chapterID)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(episode.title)
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(2)
                                Text(episode.playlist)
                                    .font(.caption)
                                    .foregroundStyle(Theme.inkSubtle)
                            }
                        }
                        .accessibilityHint("Plays this episode")
                    }
                }
                .listRowBackground(Theme.panel)
            }
        }
        .scrollContentBackground(.hidden)
        .background { Theme.background }
        .overlay {
            if matchingPlaylists.isEmpty && matchingEpisodes.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .task(id: playlists.map(\.name)) { index = buildIndex() }
    }

    /// Every episode title in the library, read from each playlist's folder.
    private func buildIndex() -> [LibrarySearch.Episode] {
        var episodes: [LibrarySearch.Episode] = []
        for playlist in playlists {
            guard let folder = try? FolderAccess.openFolder(bookmark: playlist.bookmarkData) else { continue }
            defer { folder.stopAccessingSecurityScopedResource() }
            guard let all = try? FolderAccess.chapters(in: folder).map(\.chapter) else { continue }
            let chapters = PlaylistArrangement.arranged(all, order: playlist.chapterOrder,
                                                        hidden: playlist.hiddenChapters)
            episodes += chapters.map {
                LibrarySearch.Episode(playlist: playlist.name, chapterID: $0.id, title: $0.displayTitle)
            }
        }
        return episodes
    }
}
