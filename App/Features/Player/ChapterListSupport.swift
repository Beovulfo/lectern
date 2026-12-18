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

/// The topics of the episode playing: from a topic file, or the chapters inside the audio file (as in
/// an .m4b audiobook). Tap one to play it; swipe left to flag it for review, like a chapter.
/// Its own view: it follows the time, and the rest of the list should not redraw with it.
struct EpisodeMarkersSection: View {
    let playlist: PlaylistRecord
    let onPick: () -> Void
    @Environment(AudioPlayer.self) private var player
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        let current = EpisodeMarkers.current(in: player.markers, at: player.currentTime)
        Section {
            ForEach(Array(player.markers.enumerated()), id: \.element.id) { index, marker in
                let isFlagged = playlist.flaggedTopics.contains(key(marker))
                Button {
                    player.seek(to: marker.start)
                    player.play()
                    onPick()
                } label: {
                    HStack(spacing: 10) {
                        Text(marker.title)
                            .fontWeight(index == current ? .semibold : .regular)
                            .foregroundStyle(index == current ? Theme.accent : Theme.inkMuted)
                        Spacer()
                        if isFlagged {
                            Image(systemName: "flag.fill")
                                .font(.caption)
                                .foregroundStyle(Theme.accent)
                                .accessibilityLabel("Flagged")
                        }
                        Text(Duration.seconds(marker.start), format: .time(pattern: .minuteSecond))
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(Theme.inkSubtle)
                    }
                }
                .listRowBackground(Theme.panel)
                .accessibilityValue(index == current ? "Playing now" : "")
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(isFlagged ? "Unflag" : "Flag", systemImage: isFlagged ? "flag.slash" : "flag") {
                        toggleFlag(marker)
                    }
                    .tint(Theme.hairline)
                }
                .contextMenu {
                    Button(isFlagged ? "Remove flag" : "Flag for review",
                           systemImage: isFlagged ? "flag.slash" : "flag") { toggleFlag(marker) }
                }
                .sensoryFeedback(.success, trigger: isFlagged)
            }
        } header: {
            Label("Chapters in this episode", systemImage: "list.bullet.indent")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.inkSubtle)
                .textCase(nil)
        }
    }

    private func key(_ marker: EpisodeMarker) -> String {
        TopicStudy.key(chapterID: player.currentChapter?.id ?? "", topic: marker)
    }

    private func toggleFlag(_ marker: EpisodeMarker) {
        let key = key(marker)
        if let index = playlist.flaggedTopics.firstIndex(of: key) {
            playlist.flaggedTopics.remove(at: index)
        } else {
            playlist.flaggedTopics.append(key)
        }
        try? modelContext.save()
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
