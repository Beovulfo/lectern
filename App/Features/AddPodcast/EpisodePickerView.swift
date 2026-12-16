import PlayerCore
import SwiftUI

/// A podcast's episodes, newest first: tick the ones to keep and download them into a playlist,
/// in Lectern's own storage on the iPhone or in a folder you choose (such as one in iCloud Drive).
struct EpisodePickerView: View {
    let feed: PodcastFeed
    /// The playlist to add the episodes to, when opened from its Edit screen.
    var target: PodcastTarget?
    let onAdded: (URL) -> Void

    enum Destination: Equatable {
        case lectern
        case folder(URL)
        case playlist(PodcastTarget)
    }

    /// Big feeds (thousands of episodes) start with the newest few; "Show more" adds a page at a time.
    static let firstPage = 10
    static let page = 20

    @State var selected: Set<PodcastEpisode.ID> = []
    @State var filter = ""
    @State var shownCount = Self.firstPage
    @State var destination = Destination.lectern
    @State var isPickingFolder = false
    /// File names already in the destination folder: those episodes show as downloaded.
    @State var existing: Set<String> = []
    @State var downloader = PodcastDownloader()
    @State var downloadTask: Task<Void, Never>?
    @State var problem: Problem?
    /// For "Check for new episodes": how many came out since the last download, once known.
    @State var newCount: Int?
    /// Free space on the iPhone, to warn before a download that won't fit.
    @State var freeBytes: Int64?

    private struct Problem: Identifiable {
        let id = UUID()
        let text: String
        let folder: URL?
    }

    var body: some View {
        List {
            Section {
                header
            }
            .listRowBackground(Color.clear)

            if let newCount {
                Section {
                    Label(newCount == 0 ? "No new episodes since your last download."
                          : newCount == 1 ? "1 new episode since your last download, ticked below."
                          : "\(newCount) new episodes since your last download, ticked below.",
                          systemImage: newCount == 0 ? "checkmark.circle" : "sparkles")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkMuted)
                }
                .listRowBackground(Theme.panel)
            }

            Section {
                ForEach(visibleEpisodes) { episode in
                    Button { toggle(episode) } label: {
                        EpisodeRow(
                            episode: episode,
                            isSelected: selected.contains(episode.id),
                            isDownloaded: existing.contains(episode.audioFileName),
                            status: downloader.status[episode.id]
                        )
                    }
                    .disabled(downloader.isRunning || !canPick(episode))
                }
                if hiddenCount > 0 {
                    showMoreRow
                }
            } header: {
                Text(listHeader)
            }
            .listRowBackground(Theme.panel)
        }
        .scrollContentBackground(.hidden)
        .background { Theme.background }
        .navigationTitle(feed.title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $filter, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "Filter episodes")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if downloader.isRunning {
                    Button("Stop") { downloadTask?.cancel() }
                } else {
                    Button(allVisibleSelected ? "Select none" : "Select all") { toggleAll() }
                        .disabled(pickable.isEmpty)
                }
            }
        }
        .safeAreaInset(edge: .bottom) { downloadBar }
        .navigationBarBackButtonHidden(downloader.isRunning)
        .interactiveDismissDisabled(downloader.isRunning)
        .fileImporter(isPresented: $isPickingFolder, allowedContentTypes: [.folder]) { result in
            if case .success(let folder) = result { destination = .folder(folder) }
        }
        .task(id: destination) { existing = fileNames(in: destinationFolder(create: false)) }
        .onAppear(perform: setUp)
        .onDisappear { downloadTask?.cancel() }
        .alert("Some episodes weren't downloaded", isPresented: Binding(
            get: { problem != nil }, set: { if !$0 { problem = nil } }
        ), presenting: problem) { problem in
            if let folder = problem.folder {
                Button("Open playlist") { onAdded(folder) }
            }
            Button("OK", role: .cancel) {}
        } message: { problem in
            Text(problem.text)
        }
    }

    // MARK: - Pieces

    var header: some View {
        HStack(spacing: 14) {
            PodcastArtwork(url: feed.artworkURL, size: 72)
            VStack(alignment: .leading, spacing: 4) {
                Text(feed.title)
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(3)
                if let author = feed.author {
                    Text(author)
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSubtle)
                        .lineLimit(1)
                }
            }
        }
        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
    }

    var downloadBar: some View {
        VStack(spacing: 10) {
            if downloader.isRunning {
                let total = downloader.status.count
                let finished = downloader.doneCount + downloader.failedCount
                ProgressView(value: Double(finished), total: Double(max(total, 1)))
                    .tint(Theme.accent)
                Text("Downloading \(min(finished + 1, total)) of \(total). Keep Lectern open.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkMuted)
            } else {
                if !selected.isEmpty {
                    Text(sizeText)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(isTooBig ? Theme.accent : Theme.inkSubtle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .transition(.opacity)
                }
                HStack(spacing: 12) {
                    if case .playlist(let playlist) = destination {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Add to")
                                .font(.caption2)
                                .foregroundStyle(Theme.inkSubtle)
                            Label(playlist.name, systemImage: "music.note.list")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    } else {
                        saveToMenu
                    }
                    downloadButton
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.panel))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.hairline, lineWidth: 1))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    func setUp() {
        if freeBytes == nil { freeBytes = Self.freeSpace() }
        guard let target, destination == .lectern else { return }
        destination = .playlist(target)
        guard target.checkingForNew, let folder = destinationFolder(create: false) else { return }
        let names = fileNames(in: folder)
        let fresh = (PodcastDownloader.showInfo(in: folder)?.newEpisodes(in: feed) ?? [])
            .filter { $0.isPlayable && !names.contains($0.audioFileName) }
        selected = Set(fresh.map(\.id))
        withAnimation { newCount = fresh.count }
    }

    // MARK: - Saving

    var destinationName: String {
        switch destination {
        case .lectern: "On this iPhone"
        case .folder(let url): url.lastPathComponent
        case .playlist(let playlist): playlist.name
        }
    }

    func destinationFolder(create: Bool) -> URL? {
        switch destination {
        case .lectern: try? AudioFileImport.podcastFolder(named: feed.title, create: create)
        case .folder(let url): url
        case .playlist(let playlist):
            guard let sub = EpisodeFileName.showFolder(title: feed.title,
                                                       inPlaylistFolderNamed: playlist.folder.lastPathComponent)
            else { return playlist.folder }
            let folder = playlist.folder.appending(path: sub, directoryHint: .isDirectory)
            if create { try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
            return folder
        }
    }

    func fileNames(in folder: URL?) -> Set<String> {
        guard let folder else { return [] }
        let didStart = folder.startAccessingSecurityScopedResource()
        defer { if didStart { folder.stopAccessingSecurityScopedResource() } }
        return Set((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
    }

    func startDownload() {
        guard let folder = destinationFolder(create: true) else {
            problem = Problem(text: "Lectern couldn't make a folder for this podcast.", folder: nil)
            return
        }
        let episodes = feed.episodes.filter { selected.contains($0.id) }
        downloadTask = Task {
            let didStart = folder.startAccessingSecurityScopedResource()
            defer { if didStart { folder.stopAccessingSecurityScopedResource() } }
            await downloader.download(episodes, of: feed, into: folder)
            existing = fileNames(in: folder)
            selected.subtract(episodes.filter { existing.contains($0.audioFileName) }.map(\.id))
            guard !Task.isCancelled else { return }
            let saved = downloader.doneCount
            let failures = downloader.status.values.compactMap { status -> String? in
                if case .failed(let reason) = status { reason } else { nil }
            }
            // A show added to a playlist reports the playlist's folder, not its own subfolder.
            let added = target?.folder ?? folder
            if failures.isEmpty {
                if saved > 0 { onAdded(added) }
            } else {
                let count = failures.count == 1 ? "1 episode" : "\(failures.count) episodes"
                problem = Problem(text: "\(count) couldn't be downloaded: \(failures[0])",
                                  folder: saved > 0 ? added : nil)
            }
        }
    }
}
