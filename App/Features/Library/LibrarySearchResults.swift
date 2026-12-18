import PlayerCore
import SwiftUI

/// Search results over the library: matching playlists, then episodes, then chapters in any playlist.
struct LibrarySearchResults: View {
    let query: String
    let playlists: [PlaylistRecord]
    let openPlaylist: (PlaylistRecord) -> Void
    /// Plays an episode (by chapter ID) from a time in seconds.
    let playEpisode: (PlaylistRecord, String, TimeInterval) -> Void
    /// Opens "Add a podcast" with the query, to find shows online.
    let findPodcast: (String) -> Void

    @State private var index: [LibrarySearch.Episode] = []

    private var matchingPlaylists: [PlaylistRecord] {
        playlists.filter { LibrarySearch.matches(query, $0.name) }
    }

    private var matchingEpisodes: [LibrarySearch.Episode] {
        Array(LibrarySearch.episodes(matching: query, in: index).prefix(100))
    }

    private var matchingChapters: [LibrarySearch.ChapterHit] {
        Array(LibrarySearch.chapters(matching: query, in: index).prefix(100))
    }

    private var nothingFound: Bool { matchingPlaylists.isEmpty && matchingEpisodes.isEmpty && matchingChapters.isEmpty }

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
                                playEpisode(playlist, episode.chapterID, 0)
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
            if !matchingChapters.isEmpty {
                Section("Chapters") {
                    ForEach(matchingChapters, id: \.self) { hit in
                        Button {
                            if let playlist = playlists.first(where: { $0.name == hit.episode.playlist }) {
                                playEpisode(playlist, hit.episode.chapterID, hit.chapter.start)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(hit.chapter.title)
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(2)
                                Text("\(hit.episode.title) · \(Self.clock(hit.chapter.start))")
                                    .font(.caption)
                                    .foregroundStyle(Theme.inkSubtle)
                                    .lineLimit(1)
                            }
                        }
                        .accessibilityHint("Plays the episode from this chapter")
                    }
                }
                .listRowBackground(Theme.panel)
            }
            if !nothingFound {
                Section {
                    Button { findPodcast(query) } label: {
                        Label("Search podcasts for “\(query)”", systemImage: "antenna.radiowaves.left.and.right")
                            .foregroundStyle(Theme.ink)
                    }
                }
                .listRowBackground(Theme.panel)
            }
        }
        .scrollContentBackground(.hidden)
        .background { Theme.background }
        .overlay {
            if nothingFound {
                ContentUnavailableView {
                    Label("No results for “\(query)”", systemImage: "magnifyingglass")
                } description: {
                    Text("Nothing in your playlists matches. Look for a podcast with that name to download its episodes.")
                } actions: {
                    Button("Search podcasts") { findPodcast(query) }
                        .buttonStyle(.borderedProminent)
                        .foregroundStyle(Theme.canvas)
                }
            }
        }
        .task(id: playlists.map(\.name)) { index = buildIndex() }
    }

    /// Every episode title in the library, read from each playlist's folder.
    private func buildIndex() -> [LibrarySearch.Episode] {
        var episodes: [LibrarySearch.Episode] = []
        for playlist in playlists {
            guard let folders = try? playlist.openFolders() else { continue }
            defer { folders.stopAccessing() }
            guard let items = try? folders.chapters() else { continue }
            let urls = Dictionary(items.map { ($0.chapter.id, $0.url) }, uniquingKeysWith: { first, _ in first })
            let chapters = PlaylistArrangement.arranged(items.map(\.chapter), order: playlist.chapterOrder,
                                                        hidden: playlist.hiddenChapters)
            episodes += chapters.map { chapter in
                let marks = urls[chapter.id].map { TopicFiles.topics(for: $0) } ?? []
                return LibrarySearch.Episode(playlist: playlist.name, chapterID: chapter.id, title: chapter.displayTitle,
                                             chapters: marks.map { .init(title: $0.title, start: $0.start) })
            }
        }
        return episodes
    }

    /// "1:05" or "1:02:05".
    private static func clock(_ seconds: Double) -> String {
        let total = Int(max(seconds, 0))
        let (hours, minutes, secs) = (total / 3600, total / 60 % 60, total % 60)
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, secs) : String(format: "%d:%02d", minutes, secs)
    }
}
