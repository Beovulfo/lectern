import AVFoundation
import PlayerCore
import SwiftUI

/// A chapter, or a run of chapters, picked to play from the chapter list.
enum ChapterPick: Equatable {
    case chapter(id: String)
    /// "Play what's left" or "Play flagged".
    case focus(PlayFocus)
}

/// Which chapters the list shows.
enum ChapterFilter: CaseIterable {
    case all, toListen, flagged

    var label: String {
        switch self {
        case .all: "All"
        case .toListen: "To listen"
        case .flagged: "Flagged"
        }
    }
}

/// Chapter lengths read from file headers, kept while the app runs so the list opens instantly next time.
@MainActor
enum ChapterLengths {
    private static var cache: [URL: TimeInterval] = [:]

    // iCloud files not downloaded yet may not report a length; those rows show none.
    static func length(of url: URL) async -> TimeInterval? {
        if let cached = cache[url] { return cached }
        guard let length = try? await AVURLAsset(url: url).load(.duration), length.isNumeric else { return nil }
        cache[url] = length.seconds
        return length.seconds
    }
}

/// The chapters inside the current file, when it carries its own (for example an .m4b audiobook).
/// Its own view: it follows the time, and the rest of the list should not redraw with it.
struct EpisodeMarkersSection: View {
    let onPick: () -> Void
    /// Opens the study outline; nil leaves the link out.
    var onOutline: (() -> Void)?
    @Environment(AudioPlayer.self) private var player

    var body: some View {
        let current = EpisodeMarkers.current(in: player.markers, at: player.currentTime)
        Section {
            ForEach(Array(player.markers.enumerated()), id: \.element.id) { index, marker in
                Button {
                    player.seek(to: marker.start)
                    onPick()
                } label: {
                    HStack(spacing: 10) {
                        Text(marker.title)
                            .fontWeight(index == current ? .semibold : .regular)
                            .foregroundStyle(index == current ? Theme.accent : Theme.inkMuted)
                        Spacer()
                        Text(Duration.seconds(marker.start), format: .time(pattern: .hourMinuteSecond))
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(Theme.inkSubtle)
                    }
                }
                .listRowBackground(Theme.panel)
                .accessibilityValue(index == current ? "Playing now" : "")
            }
        } header: {
            HStack {
                Label("Topics in this episode", systemImage: "list.bullet.indent")
                    .foregroundStyle(Theme.inkSubtle)
                Spacer()
                if let onOutline {
                    Button("Outline", systemImage: "chevron.forward", action: onOutline)
                        .labelStyle(TrailingIconLabelStyle())
                        .foregroundStyle(Theme.accent)
                        .accessibilityHint("Your notes, flags and covered topics")
                }
            }
            .font(.footnote.weight(.semibold))
            .textCase(nil)
        }
    }
}

extension AudioPlayer {
    /// Plays a chapter, or only what's left or flagged, in the loaded playlist.
    func play(_ pick: ChapterPick, in record: PlaylistRecord) {
        let ids = chapters.map(\.id)
        switch pick {
        case .chapter(let id):
            if let index = ids.firstIndex(of: id) { playChapter(at: index) }
        case .focus(let focus):
            playFocused(ChapterProgress.queue(chapterIDs: ids, listened: Set(record.finishedChapterIDs),
                                              flagged: Set(record.flaggedChapterIDs), focus: focus))
        }
    }
}

/// Title first, then the icon: "Outline ›".
struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.title
            configuration.icon.imageScale(.small)
        }
    }
}
