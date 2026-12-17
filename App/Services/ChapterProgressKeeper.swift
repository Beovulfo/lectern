import Foundation
import SwiftData
import UIKit

/// Keeps each playlist's listened chapters and resume points as the player moves through them,
/// whichever screen started playback: the player, the library, the lock screen or CarPlay.
@MainActor
final class ChapterProgressKeeper {
    private let context: ModelContext
    private let player: AudioPlayer
    private var observer: NSObjectProtocol?
    private var backgroundObserver: NSObjectProtocol?

    init(player: AudioPlayer, context: ModelContext) {
        self.context = context
        self.player = player
        player.resumePosition = { [weak self] playlist, id in
            self?.record(named: playlist)?.resumePosition(of: id) ?? 0
        }
        player.onChapterLeft = { [weak self] stop in
            guard let self, let record = record(named: stop.playlist) else { return }
            record.recordStop(chapterID: stop.chapterID, position: stop.position, duration: stop.duration)
            try? context.save()
        }
        observer = NotificationCenter.default.addObserver(
            forName: .chapterListened, object: player, queue: .main
        ) { [weak self] note in
            let playlist = note.userInfo?[ChapterListenedKey.playlist] as? String
            let id = note.userInfo?[ChapterListenedKey.chapterID] as? String
            MainActor.assumeIsolated {
                guard let self, let playlist, let id, let record = self.record(named: playlist) else { return }
                record.markListened(id)
                try? self.context.save()
            }
        }
        // The position was saved only by the player screen: played from the library's mini player,
        // the lock screen or CarPlay, and the app closed, it reopened on an old chapter and moment.
        backgroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.savePosition() }
        }
        watchPlayback()
        Task { [weak self] in
            // Every 30 s while playing, in case iOS ends the app in the background.
            while let self {
                try? await Task.sleep(for: .seconds(30))
                if self.player.isPlaying { self.savePosition() }
            }
        }
    }

    /// Saves on play, pause and every change of chapter, whichever screen (or none) caused it.
    private func watchPlayback() {
        withObservationTracking {
            _ = (player.isPlaying, player.navigator.currentIndex)
        } onChange: { [weak self] in
            // Called before the change: save once it has happened.
            Task { @MainActor in
                self?.savePosition()
                self?.watchPlayback()
            }
        }
    }

    private func savePosition() {
        guard let record = record(named: player.playlistName), player.currentChapter != nil else { return }
        record.savePosition(of: player)
        try? context.save()
    }

    private func record(named name: String) -> PlaylistRecord? {
        guard !name.isEmpty else { return nil }
        var descriptor = FetchDescriptor<PlaylistRecord>(predicate: #Predicate { $0.name == name })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }
}
