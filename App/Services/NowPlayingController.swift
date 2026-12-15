import MediaPlayer
import Observation
import PlayerCore

/// Connects the player to the lock screen, Control Center and headphone buttons.
@MainActor
final class NowPlayingController {
    private let player: AudioPlayer

    init(player: AudioPlayer) {
        self.player = player
        registerCommands()
        observePlayer()
    }

    private func registerCommands() {
        let center = MPRemoteCommandCenter.shared()
        handle(center.playCommand) { $0.play() }
        handle(center.pauseCommand) { $0.pause() }
        handle(center.togglePlayPauseCommand) { $0.togglePlayPause() }
        handle(center.nextTrackCommand) { $0.nextChapter() }
        handle(center.previousTrackCommand) { $0.previousChapter() }

        // iOS shows one skip size per direction on the lock screen.
        center.skipBackwardCommand.preferredIntervals = [15]
        center.skipForwardCommand.preferredIntervals = [15]
        handle(center.skipBackwardCommand) { $0.skip(.back15) }
        handle(center.skipForwardCommand) { $0.skip(.forward15) }

        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let position = event.positionTime
            return MainActor.assumeIsolated {
                self?.player.seek(to: position)
                return .success
            }
        }
    }

    private func handle(_ command: MPRemoteCommand, _ action: @escaping @MainActor @Sendable (AudioPlayer) -> Void) {
        command.addTarget { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return .commandFailed }
                action(self.player)
                return .success
            }
        }
    }

    /// Re-publishes now-playing info whenever the observed player state changes.
    private func observePlayer() {
        withObservationTracking {
            updateNowPlayingInfo()
        } onChange: { [weak self] in
            Task { @MainActor in self?.observePlayer() }
        }
    }

    private func updateNowPlayingInfo() {
        guard let chapter = player.currentChapter else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: chapter.chapter.displayTitle,
            MPMediaItemPropertyAlbumTitle: [player.playlistName, chapter.chapter.sectionTitle]
                .compactMap { $0 }
                .joined(separator: " · "),
            MPMediaItemPropertyPlaybackDuration: player.duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: player.currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: player.isPlaying ? Double(player.rate) : 0,
            MPNowPlayingInfoPropertyPlaybackQueueIndex: player.navigator.currentIndex,
            MPNowPlayingInfoPropertyPlaybackQueueCount: player.chapters.count
        ]
    }
}
