import PlayerCore
import SwiftUI

/// All chapters of the open playlist, grouped by subfolder; tap one to play it.
struct ChapterListView: View {
    let playlist: PlaylistRecord

    @Environment(AudioPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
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

    private func row(at index: Int) -> some View {
        let item = player.chapters[index]
        let isCurrent = index == player.navigator.currentIndex
        return Button {
            player.playChapter(at: index)
            dismiss()
        } label: {
            HStack {
                Text(item.chapter.title)
                    .fontWeight(isCurrent ? .semibold : .regular)
                    .foregroundStyle(isCurrent ? Theme.ink : Theme.inkMuted)
                Spacer()
                if playlist.finishedChapterIDs.contains(item.id) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.accent)
                        .accessibilityLabel("Finished")
                }
            }
        }
        .listRowBackground(Theme.panel)
        .id(index)
    }
}
