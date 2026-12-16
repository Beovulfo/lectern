import PlayerCore
import SwiftUI

/// Every topic of the episode playing, opened from the topic row in the player. Tap one to play it.
/// Without topics it explains how to get them, and offers to make them with the person's AI.
struct TopicsView: View {
    @Environment(AudioPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var showsMaker = false

    var body: some View {
        NavigationStack {
            List {
                if !player.markers.isEmpty {
                    EpisodeMarkersSection(onPick: { dismiss() })
                }
                Section {
                    Button(player.markers.isEmpty ? "Make topics with your AI" : "Make new topics with your AI",
                           systemImage: "sparkles") { showsMaker = true }
                        .foregroundStyle(Theme.accent)
                        .disabled(player.currentChapter == nil)
                        .listRowBackground(Theme.panel)
                } footer: {
                    Text("Topics come from a \u{201C}.chapters.vtt\u{201D} file next to the episode, from the podcast, "
                         + "or from chapters inside the audio file.")
                        .foregroundStyle(Theme.inkSubtle)
                }
            }
            .scrollContentBackground(.hidden)
            .background { Theme.background }
            .navigationTitle(player.currentChapter?.chapter.displayTitle ?? "Topics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(isPresented: $showsMaker) {
                if let current = player.currentChapter {
                    TopicMakerView(audio: current.url, episodeTitle: current.chapter.displayTitle,
                                   duration: player.duration)
                }
            }
        }
    }
}
