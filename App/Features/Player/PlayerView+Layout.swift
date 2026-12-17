import PlayerCore
import SwiftUI

/// The player's pieces, shared by the phone column and the wide layout (iPad on its side, a Mac window).
extension PlayerView {
    /// The layout for the window's shape, which it measures itself.
    var adaptiveLayout: some View {
        layout
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: Bool.self) { proxy in
                proxy.size.width >= 760 && proxy.size.width > proxy.size.height * 1.15
            } action: { isWide = $0 }
    }

    /// Side by side in a wide, short window; one column otherwise.
    @ViewBuilder private var layout: some View {
        if isWide {
            // A wide, short window (iPad on its side, a Mac window): the transcript fills the left;
            // the title sits over the controls and dock on the right, so neither column is half empty.
            HStack(alignment: .top, spacing: 28) {
                VStack(spacing: 0) {
                    chapterStrip
                    stage
                }
                .padding(.bottom, 8)
                VStack(spacing: 0) {
                    header
                    Spacer(minLength: 16)
                    controls
                }
                .frame(width: 400)
            }
        } else {
            VStack(spacing: 0) {
                header
                chapterStrip
                stage
                controls
            }
            // Wide but tall (iPad upright): a comfortable column in the middle.
            .frame(maxWidth: 680)
        }
    }

    var header: some View {
        NowPlayingHeader(
            caption: chapterCaption,
            title: player.currentChapter?.chapter.displayTitle ?? "No audio files in this folder",
            playlistName: playlist.name,
            artwork: player.currentChapter.flatMap { player.artworkImage(for: $0) }
        )
        .padding(.top, 4)
    }

    @ViewBuilder var chapterStrip: some View {
        // With topics the scrub bar is the episode's map, so the chapter strip steps aside:
        // one bar on screen, and "Chapter 3 of 5" above still says where you are.
        if player.chapters.count > 1, player.markers.count < 2 {
            ChapterStrip(titles: player.chapters.map(\.chapter.displayTitle),
                         current: player.navigator.currentIndex) { player.playChapter(at: $0) }
                // A taller touch area than the bar it draws; the layout keeps the old spacing.
                .padding(.top, 4)
                .padding(.bottom, -10)
        }
    }

    var stage: some View {
        // The transcript (or the waves) gets its own card, so it never runs into the title.
        // Waves and the scrub bar follow the time twice a second; with the screen locked or
        // the app in the background nobody sees them, so they stop to save battery.
        Group {
            if scenePhase != .background { WaveformView(player: player) } else { Color.clear }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, minHeight: 200, maxHeight: .infinity)
        .background { StageCardBackground() }
        .padding(.top, 16)
    }

    /// Scrub bar, transport, bookmark jumps and the action dock.
    var controls: some View {
        VStack(spacing: 0) {
            Group {
                if scenePhase != .background {
                    ProgressSlider(player: player, marks: chapterMarks, topics: player.markers)
                } else {
                    Color.clear
                }
            }
            .padding(.top, 18)

            HStack {
                Button("Previous chapter", systemImage: "backward.end.fill") { player.previousChapter() }
                    .disabled(player.chapters.isEmpty)
                    .labelStyle(.iconOnly)
                    .foregroundStyle(Theme.inkMuted)
                Spacer(minLength: 4)
                skipButton(.back30)
                skipButton(.back15)
                Spacer(minLength: 4)
                Button(player.isPlaying ? "Pause" : "Play",
                       systemImage: player.isPlaying ? "pause.fill" : "play.fill") {
                    player.togglePlayPause()
                }
                .labelStyle(.iconOnly)
                .buttonStyle(PlayButtonStyle())
                Spacer(minLength: 4)
                skipButton(.forward15)
                skipButton(.forward30)
                Spacer(minLength: 4)
                Button("Next chapter", systemImage: "forward.end.fill") { player.nextChapter() }
                    .disabled(!player.navigator.hasNext)
                    .labelStyle(.iconOnly)
                    .foregroundStyle(Theme.inkMuted)
            }
            // Fixed-size controls: past this size the skip labels truncate. VoiceOver still reads them in full.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(.top, 14)

            if !bookmarkSpots.isEmpty { bookmarkJumps.padding(.top, 14) }

            actionDock
                .padding(.top, 16)
        }
    }

    private func skipButton(_ interval: SkipInterval) -> some View {
        Button {
            player.skip(interval)
        } label: {
            Text(interval.seconds < 0 ? "−\(Int(-interval.seconds))" : "+\(Int(interval.seconds))")
        }
        .buttonStyle(PanelButtonStyle())
        .accessibilityLabel(interval.label)
    }
}
