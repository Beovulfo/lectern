import SwiftUI

/// All chapters of the open playlist; tap one to play it.
struct ChapterListView: View {
    let playlist: PlaylistRecord

    @Environment(AudioPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(Array(player.chapters.enumerated()), id: \.element.id) { index, item in
                Button {
                    player.playChapter(at: index)
                    dismiss()
                } label: {
                    HStack {
                        Text(item.chapter.title)
                            .fontWeight(index == player.navigator.currentIndex ? .semibold : .regular)
                            .foregroundStyle(index == player.navigator.currentIndex ? Theme.ink : Theme.inkMuted)
                        Spacer()
                        if playlist.finishedChapterIDs.contains(item.id) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Theme.accent)
                                .accessibilityLabel("Finished")
                        }
                    }
                }
                .listRowBackground(Theme.panel)
            }
            .scrollContentBackground(.hidden)
            .background { Theme.background }
            .navigationTitle("Chapters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Done") { dismiss() }
            }
        }
    }
}
