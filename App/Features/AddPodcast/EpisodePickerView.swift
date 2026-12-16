import PlayerCore
import SwiftUI

/// A podcast's episodes, newest first: tick the ones to keep and download them into a playlist,
/// in Lectern's own storage on the iPhone or in a folder you choose (such as one in iCloud Drive).
struct EpisodePickerView: View {
    let feed: PodcastFeed
    let onAdded: (URL) -> Void

    private enum Destination: Equatable {
        case lectern
        case folder(URL)
    }

    @State private var selected: Set<PodcastEpisode.ID> = []
    @State private var filter = ""
    @State private var destination = Destination.lectern
    @State private var isPickingFolder = false
    /// File names already in the destination folder: those episodes show as downloaded.
    @State private var existing: Set<String> = []
    @State private var downloader = PodcastDownloader()
    @State private var downloadTask: Task<Void, Never>?
    @State private var problem: Problem?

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
            } header: {
                Text(visibleEpisodes.count == feed.episodes.count
                     ? "\(feed.episodes.count) episodes" : "\(visibleEpisodes.count) of \(feed.episodes.count) episodes")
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

    private var header: some View {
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

    private var downloadBar: some View {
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
                HStack(spacing: 12) {
                    Menu {
                        Button("On this iPhone, in Lectern", systemImage: "iphone") { destination = .lectern }
                        Button("Choose a folder…", systemImage: "folder") { isPickingFolder = true }
                    } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Save to")
                                .font(.caption2)
                                .foregroundStyle(Theme.inkSubtle)
                            Label(destinationName, systemImage: destination == .lectern ? "iphone" : "folder")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityLabel("Save to \(destinationName)")
                    Button(action: startDownload) {
                        Text(selected.isEmpty ? "Download" : "Download \(selected.count)")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(selected.isEmpty ? Theme.hairline : Theme.accent))
                            .foregroundStyle(selected.isEmpty ? Theme.inkSubtle : Theme.canvas)
                    }
                    .disabled(selected.isEmpty)
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.panel))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.hairline, lineWidth: 1))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    // MARK: - Episodes

    private var visibleEpisodes: [PodcastEpisode] {
        let term = filter.trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty else { return feed.episodes }
        return feed.episodes.filter { $0.title.localizedStandardContains(term) }
    }

    private func canPick(_ episode: PodcastEpisode) -> Bool {
        episode.isPlayable && !existing.contains(episode.audioFileName)
    }

    private var pickable: [PodcastEpisode] { visibleEpisodes.filter(canPick) }

    private var allVisibleSelected: Bool {
        !pickable.isEmpty && pickable.allSatisfy { selected.contains($0.id) }
    }

    private func toggle(_ episode: PodcastEpisode) {
        if selected.contains(episode.id) { selected.remove(episode.id) } else { selected.insert(episode.id) }
    }

    private func toggleAll() {
        if allVisibleSelected {
            selected.subtract(pickable.map(\.id))
        } else {
            selected.formUnion(pickable.map(\.id))
        }
    }

    // MARK: - Saving

    private var destinationName: String {
        switch destination {
        case .lectern: "On this iPhone"
        case .folder(let url): url.lastPathComponent
        }
    }

    private func destinationFolder(create: Bool) -> URL? {
        switch destination {
        case .lectern: try? AudioFileImport.podcastFolder(named: feed.title, create: create)
        case .folder(let url): url
        }
    }

    private func fileNames(in folder: URL?) -> Set<String> {
        guard let folder else { return [] }
        let didStart = folder.startAccessingSecurityScopedResource()
        defer { if didStart { folder.stopAccessingSecurityScopedResource() } }
        return Set((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
    }

    private func startDownload() {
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
            if failures.isEmpty {
                if saved > 0 { onAdded(folder) }
            } else {
                let count = failures.count == 1 ? "1 episode" : "\(failures.count) episodes"
                problem = Problem(text: "\(count) couldn't be downloaded: \(failures[0])",
                                  folder: saved > 0 ? folder : nil)
            }
        }
    }
}

/// One episode: tick, title, date, length, and whether it has a transcript or is already saved.
private struct EpisodeRow: View {
    let episode: PodcastEpisode
    let isSelected: Bool
    let isDownloaded: Bool
    let status: PodcastDownloader.Status?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(isSelected && !isDownloaded ? Theme.accent : Theme.inkSubtle)
                .frame(width: 26)
                .padding(.top, 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(episode.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(isDownloaded || !episode.isPlayable ? Theme.inkSubtle : Theme.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    Text(caption)
                    if episode.transcript != nil {
                        Image(systemName: "captions.bubble")
                            .accessibilityLabel("Has a transcript")
                    }
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.inkSubtle)
                if case .downloading(let fraction) = status {
                    ProgressView(value: fraction)
                        .tint(Theme.accent)
                        .padding(.top, 2)
                } else if case .failed = status {
                    Label("Couldn't download", systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(Theme.inkMuted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var icon: String {
        if isDownloaded || status == .done { return "checkmark.circle" }
        return isSelected ? "checkmark.circle.fill" : "circle"
    }

    private var caption: String {
        var parts: [String] = []
        if let date = episode.published { parts.append(date.formatted(date: .abbreviated, time: .omitted)) }
        if let duration = episode.duration, duration > 0 {
            parts.append(Duration.seconds(duration).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))
        }
        if isDownloaded || status == .done { parts.append("Downloaded") }
        if !episode.isPlayable { parts.append("Format not supported") }
        return parts.joined(separator: " · ")
    }
}
