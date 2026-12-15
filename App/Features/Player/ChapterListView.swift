import AVFoundation
import PlayerCore
import SwiftUI

/// All chapters of the open playlist, grouped by subfolder; tap one to play it.
struct ChapterListView: View {
    let playlist: PlaylistRecord

    @Environment(AudioPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var lengths: [String: TimeInterval] = [:]

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    if !player.markers.isEmpty { markerSection }
                    ForEach(sections, id: \.indices.lowerBound) { section in
                        Section {
                            ForEach(section.indices, id: \.self) { index in
                                row(at: index)
                            }
                        } header: {
                            if let title = section.title {
                                Label(title, systemImage: "folder")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Theme.inkSubtle)
                                    .textCase(nil)
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .background { Theme.background }
                .onAppear { proxy.scrollTo(player.navigator.currentIndex, anchor: .center) }
            }
            .task { await loadLengths() }
            .navigationTitle("Chapters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Done") { dismiss() }
            }
        }
    }

    private var sections: [ChapterSection] {
        ChapterList.sections(of: player.chapters.map(\.chapter))
    }

    /// The chapters inside the current file, when it carries its own (for example an .m4b audiobook).
    private var markerSection: some View {
        let current = EpisodeMarkers.current(in: player.markers, at: player.currentTime)
        return Section {
            ForEach(Array(player.markers.enumerated()), id: \.element.id) { index, marker in
                Button {
                    player.seek(to: marker.start)
                    dismiss()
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
            Label("In this episode", systemImage: "list.bullet.indent")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.inkSubtle)
                .textCase(nil)
        }
    }

    private func row(at index: Int) -> some View {
        let item = player.chapters[index]
        let isCurrent = index == player.navigator.currentIndex
        return Button {
            player.playChapter(at: index)
            dismiss()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: player.isPlaying ? "speaker.wave.2.fill" : "speaker.fill")
                    .font(.footnote)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 20)
                    .opacity(isCurrent ? 1 : 0)
                    .accessibilityHidden(true)
                Text(item.chapter.displayTitle)
                    .fontWeight(isCurrent ? .semibold : .regular)
                    .foregroundStyle(isCurrent ? Theme.accent : Theme.inkMuted)
                Spacer()
                if let length = lengths[item.id] {
                    Text(Duration.seconds(length), format: .time(pattern: .minuteSecond))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(Theme.inkSubtle)
                }
                if playlist.finishedChapterIDs.contains(item.id) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.accent)
                        .accessibilityLabel("Finished")
                }
            }
        }
        .listRowBackground(Theme.panel)
        .accessibilityValue(isCurrent ? "Current chapter" : "")
        .id(index)
    }

    // ponytail: iCloud files not downloaded yet may not report a length; those rows show none.
    /// Reads each chapter's length from its file header, one at a time.
    private func loadLengths() async {
        for item in player.chapters where lengths[item.id] == nil {
            if let length = try? await AVURLAsset(url: item.url).load(.duration), length.isNumeric {
                lengths[item.id] = length.seconds
            }
        }
    }
}
