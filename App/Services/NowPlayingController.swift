import AVFoundation
import MediaPlayer
import UIKit
import Observation
import PlayerCore

/// Connects the player to the lock screen, Control Center and headphone buttons.
@MainActor
final class NowPlayingController {
    private let player: AudioPlayer
    /// Artwork per folder, so the cover file is read once per playlist load. Emptied when a
    /// playlist is loaded, so a cover added, changed or removed shows the next time it opens.
    private var artworkCache: [URL: MPMediaItemArtwork] = [:]
    private var artworkCacheLoad = -1

    init(player: AudioPlayer) {
        self.player = player
        registerCommands()
        observePlayer()
        showChapterButtonsInTheCar()
        NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil,
                                               queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.showChapterButtonsInTheCar() }
        }
    }

    /// CarPlay's Now Playing screen shows the 15 s skip buttons in place of previous/next whenever
    /// skipping is on, so in the car skipping is turned off and the buttons move between episodes.
    private func showChapterButtonsInTheCar() {
        let inCar = AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.portType == .carAudio }
        let center = MPRemoteCommandCenter.shared()
        center.skipBackwardCommand.isEnabled = !inCar
        center.skipForwardCommand.isEnabled = !inCar
    }

    private func registerCommands() {
        let center = MPRemoteCommandCenter.shared()
        handle(center.playCommand) { $0.play() }
        handle(center.pauseCommand) { $0.pause() }
        handle(center.togglePlayPauseCommand) { $0.togglePlayPause() }
        // The lock screen and Control Center show the 15 s skip buttons. Headphone next/previous
        // gestures (such as an AirPods double or triple press) arrive as track commands: chapters.
        center.skipBackwardCommand.preferredIntervals = [15]
        center.skipForwardCommand.preferredIntervals = [15]
        handle(center.skipBackwardCommand) { $0.skip(.back15) }
        handle(center.skipForwardCommand) { $0.skip(.forward15) }
        handle(center.nextTrackCommand) { $0.nextChapter() }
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
        let subtitle = [player.playlistName, chapter.chapter.sectionTitle].compactMap { $0 }.joined(separator: " · ")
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
        if let folder = player.sourceFolder(of: chapter) {
            info[MPMediaItemPropertyArtwork] = artwork(for: folder, episodeFolder: chapter.url.deletingLastPathComponent())
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    /// The cover in the episode's own folder (a subfolder), else the cover of the source folder it
    /// belongs to, else the Lectern artwork. In a combined playlist that is the episode's own show,
    /// never another source's cover, so removing a show's episodes also takes its artwork away.
    private func artwork(for folder: URL, episodeFolder: URL) -> MPMediaItemArtwork? {
        if artworkCacheLoad != player.loadCount {
            artworkCache = [:]
            artworkCacheLoad = player.loadCount
        }
        let folders = episodeFolder.standardizedFileURL == folder.standardizedFileURL ? [folder] : [episodeFolder, folder]
        if let cached = artworkCache[folders[0]] { return cached }
        let image = folders.lazy.compactMap(Self.coverImage(in:)).first ?? UIImage(named: "Artwork")
        let artwork = image.map(Self.makeArtwork)
        artworkCache[folders[0]] = artwork
        return artwork
    }

    /// A cover.jpg, cover.png, folder.jpg or folder.png in the folder, any letter case.
    private static func coverImage(in folder: URL) -> UIImage? {
        let names: Set = ["cover.jpg", "cover.jpeg", "cover.png", "folder.jpg", "folder.jpeg", "folder.png"]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.first { names.contains($0.lastPathComponent.lowercased()) }
            .flatMap { UIImage(contentsOfFile: $0.path) }
    }

    /// Nonisolated so the request handler is not tied to the main actor; iOS calls it from other threads.
    private nonisolated static func makeArtwork(_ image: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }
}
