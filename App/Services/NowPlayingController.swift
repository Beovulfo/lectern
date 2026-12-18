import AVFoundation
import MediaPlayer
import UIKit
import Observation
import PlayerCore

/// Connects the player to the lock screen, Control Center and headphone buttons.
@MainActor
final class NowPlayingController {
    private let player: AudioPlayer
    /// The lock screen picture last sent, so the same artwork object is reused while it doesn't change.
    private var lastArtwork: (image: UIImage?, artwork: MPMediaItemArtwork?)?

    init(player: AudioPlayer) {
        self.player = player
        registerCommands()
        observePlayer()
        showChapterButtonsInTheCar()
        // While the mic is on (hands-free), iOS can send an AirPods press as "mute the mic" instead of
        // play/pause. Treat it as the press: end the answer, or play/pause, and keep the mic on.
        NotificationCenter.default.addObserver(forName: AVAudioApplication.inputMuteStateChangeNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.airPodsPressedWhileMicOn() }
        }
        NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil,
                                               queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.showChapterButtonsInTheCar() }
        }
    }

    /// CarPlay's Now Playing screen shows the 10 s skip buttons in place of previous/next whenever
    /// skipping is on, so in the car skipping is turned off and the buttons move between episodes.
    private func showChapterButtonsInTheCar() {
        let inCar = AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.portType == .carAudio }
        let center = MPRemoteCommandCenter.shared()
        center.skipBackwardCommand.isEnabled = !inCar
        center.skipForwardCommand.isEnabled = !inCar
    }

    private func airPodsPressedWhileMicOn() {
        guard AVAudioApplication.shared.isInputMuted else { return }
        try? AVAudioApplication.shared.setInputMuted(false)
        if QuickActions.shared.finishAnswer?() != true { player.togglePlayPause() }
    }

    private func registerCommands() {
        let center = MPRemoteCommandCenter.shared()
        // While a Recall answer is being recorded, a press on the AirPods saves it.
        handle(center.playCommand) { if QuickActions.shared.finishAnswer?() != true { $0.play() } }
        handle(center.pauseCommand) { if QuickActions.shared.finishAnswer?() != true { $0.pause() } }
        handle(center.togglePlayPauseCommand) { if QuickActions.shared.finishAnswer?() != true { $0.togglePlayPause() } }
        // The lock screen and Control Center show the 10 s skip buttons. Headphone next/previous
        // gestures (such as an AirPods double or triple press) arrive as track commands: chapters.
        center.skipBackwardCommand.preferredIntervals = [10]
        center.skipForwardCommand.preferredIntervals = [10]
        handle(center.skipBackwardCommand) { $0.skip(.back10) }
        handle(center.skipForwardCommand) { $0.skip(.forward10) }
        // At a Recall question, next skips it and plays on.
        handle(center.nextTrackCommand) {
            guard QuickActions.shared.skipAnswer?() != true else { return }
            if $0.quiz.prompt != nil { $0.skipQuizQuestion() } else { $0.nextChapter() }
        }
        handle(center.previousTrackCommand) { $0.previousChapter() }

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

    private func elapsedOnSeek() -> TimeInterval {
        _ = player.seekCount
        return player.untrackedTime
    }

    private func updateNowPlayingInfo() {
        guard let chapter = player.currentChapter else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        // With topics, the one playing leads ("Blocked vs interleaved · Study Skills"): the lock
        // screen and CarPlay then show where in the episode you are.
        let topic = player.currentTopic.flatMap { player.markers.indices.contains($0) ? player.markers[$0].title : nil }
        let subtitle = [topic, player.playlistName, chapter.chapter.sectionTitle].compactMap { $0 }
            .joined(separator: " · ")
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: chapter.chapter.displayTitle,
            MPMediaItemPropertyArtist: subtitle,
            MPMediaItemPropertyAlbumTitle: player.playlistName,
            MPMediaItemPropertyPlaybackDuration: player.duration,
            // iOS moves the lock screen clock on by itself from the rate, so this is sent again
            // only on play, pause, seek or a new chapter, not twice a second.
            MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsedOnSeek(),
            MPNowPlayingInfoPropertyPlaybackRate: player.isPlaying ? Double(player.rate) : 0,
            MPNowPlayingInfoPropertyPlaybackQueueIndex: player.navigator.currentIndex,
            MPNowPlayingInfoPropertyPlaybackQueueCount: player.chapters.count
        ]
        info[MPMediaItemPropertyArtwork] = artwork(for: chapter)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    /// The playlist's artwork for this chapter (see `AudioPlayer.artworkImage(for:)`), else the Lectern artwork.
    private func artwork(for chapter: AudioPlayer.LoadedChapter) -> MPMediaItemArtwork? {
        let image = player.artworkImage(for: chapter) ?? UIImage(named: "Artwork")
        if let lastArtwork, lastArtwork.image === image { return lastArtwork.artwork }
        let artwork = image.map(Self.makeArtwork)
        lastArtwork = (image, artwork)
        return artwork
    }

    /// Nonisolated so the request handler is not tied to the main actor; iOS calls it from other threads.
    private nonisolated static func makeArtwork(_ image: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }
}
