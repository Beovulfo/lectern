import Foundation
import SwiftData

/// Keeps each playlist's listened chapters and resume points as the player moves through them,
/// whichever screen started playback: the player, the library, the lock screen or CarPlay.
@MainActor
final class ChapterProgressKeeper {
    private let context: ModelContext
    private var observer: NSObjectProtocol?

    init(player: AudioPlayer, context: ModelContext) {
        self.context = context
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
    }

    private func record(named name: String) -> PlaylistRecord? {
        guard !name.isEmpty else { return nil }
        var descriptor = FetchDescriptor<PlaylistRecord>(predicate: #Predicate { $0.name == name })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }
}
