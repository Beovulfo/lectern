import PlayerCore
import SwiftUI

/// Now playing: chapter title, progress, skip and chapter controls, chapter list.
struct PlayerView: View {
    let playlist: PlaylistRecord

    @Environment(AudioPlayer.self) private var player
    @Environment(\.scenePhase) private var scenePhase
    @State private var showsChapters = false

    private static let speeds: [Float] = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]

    var body: some View {
        @Bindable var player = player

        VStack(spacing: 28) {
            Spacer()
            VStack(spacing: 6) {
                Text(player.currentChapter?.chapter.title ?? "No audio files in this folder")
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                Text("Chapter \(player.navigator.currentIndex + 1) of \(player.chapters.count)")
                    .foregroundStyle(.secondary)
            }

            ProgressSlider(player: player)

            HStack(spacing: 24) {
                skipButton(.back30)
                skipButton(.back15)
                Button(player.isPlaying ? "Pause" : "Play",
                       systemImage: player.isPlaying ? "pause.circle.fill" : "play.circle.fill") {
                    player.togglePlayPause()
                }
                .font(.system(size: 64))
                skipButton(.forward15)
                skipButton(.forward30)
            }
            .labelStyle(.iconOnly)

            HStack {
                Button("Previous chapter", systemImage: "backward.end.fill") { player.previousChapter() }
                    .disabled(player.chapters.isEmpty)
                Spacer()
                Menu {
                    Picker("Speed", selection: $player.rate) {
                        ForEach(Self.speeds, id: \.self) { Text("\($0, specifier: "%g")x").tag($0) }
                    }
                } label: {
                    Text("\(player.rate, specifier: "%g")x").font(.headline.monospacedDigit())
                }
                Spacer()
                Button("Next chapter", systemImage: "forward.end.fill") { player.nextChapter() }
                    .disabled(!player.navigator.hasNext)
            }
            .font(.title2)
            .labelStyle(.iconOnly)
            .padding(.horizontal, 40)
            Spacer()
        }
        .padding()
        .navigationTitle(playlist.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Chapters", systemImage: "list.bullet") { showsChapters = true }
        }
        .sheet(isPresented: $showsChapters) {
            ChapterListView(playlist: playlist)
        }
        .onAppear {
            player.onChapterFinished = { [playlist] id in
                if !playlist.finishedChapterIDs.contains(id) { playlist.finishedChapterIDs.append(id) }
            }
        }
        .onChange(of: player.navigator.currentIndex) { savePosition() }
        .onChange(of: player.isPlaying) { savePosition() }
        .onChange(of: scenePhase) { savePosition() }
        .onDisappear { savePosition() }
    }

    private func skipButton(_ interval: SkipInterval) -> some View {
        Button(interval.label, systemImage: interval.systemImage) { player.skip(interval) }
            .font(.title)
    }

    private func savePosition() {
        playlist.currentChapterIndex = player.navigator.currentIndex
        playlist.positionSeconds = player.currentTime
        playlist.lastPlayedAt = .now
    }
}

private struct ProgressSlider: View {
    let player: AudioPlayer
    @State private var scrubPosition: Double?

    var body: some View {
        VStack(spacing: 4) {
            Slider(
                value: Binding(
                    get: { scrubPosition ?? player.currentTime },
                    set: { scrubPosition = $0 }
                ),
                in: 0...max(player.duration, 1)
            ) { editing in
                if !editing, let target = scrubPosition {
                    player.seek(to: target)
                    scrubPosition = nil
                }
            }
            HStack {
                Text(Duration.seconds(scrubPosition ?? player.currentTime), format: .time(pattern: .minuteSecond))
                Spacer()
                Text(Duration.seconds(player.duration), format: .time(pattern: .minuteSecond))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }
}
