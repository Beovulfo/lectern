import PlayerCore
import SwiftUI

/// The episode picker's download bar pieces, page control and download size.
extension EpisodePickerView {
    // MARK: - Episodes

    /// Every episode matching the filter; the filter searches the whole feed, not only the shown page.
    var matchingEpisodes: [PodcastEpisode] {
        let term = filter.trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty else { return feed.episodes }
        return feed.episodes.filter { $0.title.localizedStandardContains(term) }
    }

    var visibleEpisodes: [PodcastEpisode] { Array(matchingEpisodes.prefix(shownCount)) }

    var hiddenCount: Int { max(matchingEpisodes.count - shownCount, 0) }

    var listHeader: String {
        let total = feed.episodes.count
        let matching = matchingEpisodes.count
        if matching < total { return "\(matching) of \(total) episodes match" }
        if hiddenCount > 0 { return "Newest \(visibleEpisodes.count) of \(total) episodes" }
        return total == 1 ? "1 episode" : "\(total) episodes"
    }

    func canPick(_ episode: PodcastEpisode) -> Bool {
        episode.isPlayable && !existing.contains(episode.audioFileName)
    }

    var pickable: [PodcastEpisode] { visibleEpisodes.filter(canPick) }

    var allVisibleSelected: Bool {
        !pickable.isEmpty && pickable.allSatisfy { selected.contains($0.id) }
    }

    func toggle(_ episode: PodcastEpisode) {
        if selected.contains(episode.id) { selected.remove(episode.id) } else { selected.insert(episode.id) }
    }

    func toggleAll() {
        if allVisibleSelected {
            selected.subtract(pickable.map(\.id))
        } else {
            selected.formUnion(pickable.map(\.id))
        }
    }

    // MARK: - Size

    var selectedEpisodes: [PodcastEpisode] { feed.episodes.filter { selected.contains($0.id) } }

    var selectedBytes: Int64 { selectedEpisodes.compactMap(\.byteCount).reduce(0, +) }

    var isTooBig: Bool { freeBytes.map { selectedBytes > $0 } ?? false }

    /// "3 episodes · 142 MB", "about" when the feed leaves some sizes out, and a warning when it won't fit.
    var sizeText: String {
        let count = selected.count == 1 ? "1 episode" : "\(selected.count) episodes"
        let sized = selectedEpisodes.filter { $0.byteCount != nil }.count
        guard sized > 0 else { return count }
        let size = (sized < selected.count ? "at least " : "") + ByteSize.text(selectedBytes)
        if isTooBig, let freeBytes { return "\(count) · \(size). Only \(ByteSize.text(freeBytes)) free on this iPhone." }
        return "\(count) · \(size)"
    }

    static func freeSpace() -> Int64? {
        let home = URL(filePath: NSHomeDirectory())
        let values = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return values?.volumeAvailableCapacityForImportantUsage
    }

    var saveToMenu: some View {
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
    }

    var downloadButton: some View {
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

    /// "Show 20 more" and "Show all", under the newest episodes.
    var showMoreRow: some View {
        HStack {
            Button("Show \(min(Self.page, hiddenCount)) more") { shownCount += Self.page }
            Spacer()
            if hiddenCount > Self.page {
                Button("Show all") { shownCount = Int.max }
            }
        }
        .buttonStyle(.borderless)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Theme.accent)
    }
}

/// An existing playlist to add a show's episodes to, from its Edit screen.
struct PodcastTarget: Equatable {
    /// The playlist's folders, already opened for access by the Edit screen.
    let sourceFolders: [URL]
    let name: String
    /// "Check for new episodes": the folder this show was downloaded into.
    var showFolder: URL?
    /// "Check for new episodes": tick the episodes out since the last download.
    var checkingForNew: Bool { showFolder != nil }
}

/// One episode: tick, title, date, length, and whether it has a transcript or is already saved.
struct EpisodeRow: View {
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
