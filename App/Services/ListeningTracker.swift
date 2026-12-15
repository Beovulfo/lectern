import Foundation
import Observation
import SwiftData

/// Adds up listening time while the player is playing, in 10-second steps, into `ListeningDay` records.
@MainActor
final class ListeningTracker {
    private static let step: TimeInterval = 10

    private let player: AudioPlayer
    private let context: ModelContext
    private var timer: Timer?
    private var chapterObserver: NSObjectProtocol?

    init(player: AudioPlayer, context: ModelContext) {
        self.player = player
        self.context = context
        timer = Timer.scheduledTimer(withTimeInterval: Self.step, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        chapterObserver = NotificationCenter.default.addObserver(
            forName: .chapterListened, object: player, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.chapterFinished() }
        }
    }

    /// Called when a chapter has been listened to (played to 95%).
    func chapterFinished() {
        today().chaptersFinished += 1
        try? context.save()
    }

    private func tick() {
        guard player.isPlaying, !player.playlistName.isEmpty else { return }
        let record = today()
        let listened = Self.step * Double(player.rate)
        record.seconds += listened
        record.secondsByPlaylist[player.playlistName, default: 0] += listened
        try? context.save()
    }

    private func today() -> ListeningDay {
        let start = Calendar.current.startOfDay(for: .now)
        let descriptor = FetchDescriptor<ListeningDay>(predicate: #Predicate { $0.day == start })
        if let existing = try? context.fetch(descriptor).first { return existing }
        let record = ListeningDay(day: start)
        context.insert(record)
        return record
    }
}
