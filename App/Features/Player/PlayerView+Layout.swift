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
            // the title sits over the controls on the right, so neither column is half empty.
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
            artwork: player.currentChapter.flatMap { player.artworkImage(for: $0) },
            changeArtwork: { showsArtwork = true }
        )
        .padding(.top, 4)
    }

    var chapterStrip: some View {
        // Chapters at the top, the Chapters list just before the bar; topics split the scrub
        // bar at the bottom, so the two bars never mix.
        HStack(spacing: 12) {
            iconButton("Episodes", systemImage: "list.bullet", size: 44) { showsChapters = true }
            if player.chapters.count > 1 {
                ChapterStrip(titles: player.chapters.map(\.chapter.displayTitle),
                             current: player.navigator.currentIndex) { player.playChapter(at: $0) }
            } else {
                Spacer()
            }
        }
        // A taller touch area than the bar it draws; the layout keeps the old spacing.
        .padding(.top, 4)
        .padding(.bottom, -12)
    }

    var stage: some View {
        // The transcript (or the waves) sits right on the background: no card around it.
        // Waves and the scrub bar follow the time twice a second; with the screen locked or
        // the app in the background nobody sees them, so they stop to save battery.
        Group {
            if scenePhase != .background { WaveformView(player: player) } else { Color.clear }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 200, maxHeight: .infinity)
        .padding(.top, 12)
    }

    /// Study actions, scrub bar and the transport row.
    var controls: some View {
        VStack(spacing: 0) {
            // Clip and notes sit small above the bar; bookmark jumps on the left.
            HStack(spacing: 0) {
                if !bookmarkSpots.isEmpty { bookmarkJumps }
                Spacer(minLength: 0)
                studyActions
            }
            .padding(.top, 10)

            Group {
                if scenePhase != .background {
                    ProgressSlider(player: player, marks: chapterMarks, topics: player.markers)
                } else {
                    Color.clear
                }
            }
            .padding(.top, 6)

            // One row at the bottom, where the thumb rests: Bookmark, the skips around Play, Record.
            // Play is the only round shape.
            HStack {
                iconButton("Bookmark", spoken: "Bookmark this moment", systemImage: "bookmark.fill",
                           tint: Theme.accent) { _ = addBookmark() }
                    .symbolEffect(.bounce, value: bookmarkCount)
                    .sensoryFeedback(.success, trigger: bookmarkCount)
                    .disabled(player.currentChapter == nil)
                Spacer(minLength: 4)
                SkipButton(interval: .back10)
                Spacer(minLength: 4)
                Button(player.isPlaying ? "Pause" : "Play",
                       systemImage: player.isPlaying ? "pause.fill" : "play.fill") {
                    player.togglePlayPause()
                }
                .labelStyle(.iconOnly)
                .buttonStyle(PlayButtonStyle())
                Spacer(minLength: 4)
                SkipButton(interval: .forward10)
                Spacer(minLength: 4)
                recordButton
            }
            .padding(.top, 12)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
    }
}
