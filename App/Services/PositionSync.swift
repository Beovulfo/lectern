import Foundation
import PlayerCore
import SwiftData

/// Keeps where each playlist was left off in step across devices, through iCloud key-value storage.
/// Runs only when `Features.iCloudSync` is on; it needs the iCloud key-value capability
/// (see the note in `project.yml`).
@MainActor
final class PositionSync {
    private static let interval: TimeInterval = 15

    private let context: ModelContext
    private let store = NSUbiquitousKeyValueStore.default
    private var timer: Timer?
    private var observer: NSObjectProtocol?
    /// When each playlist's position was last sent or received, so it isn't sent back.
    private var lastSynced: [String: Date] = [:]

    init(context: ModelContext) {
        self.context = context
        observer = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: store, queue: .main
        ) { [weak self] note in
            let keys = note.userInfo?[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String] ?? []
            MainActor.assumeIsolated { self?.pull(keys: keys) }
        }
        store.synchronize()
        pull(keys: Array(store.dictionaryRepresentation.keys))
        timer = Timer.scheduledTimer(withTimeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.push() }
        }
    }

    /// Sends positions saved on this device since they were last synced.
    func push() {
        guard let playlists = try? context.fetch(FetchDescriptor<PlaylistRecord>()) else { return }
        for playlist in playlists {
            guard let saved = playlist.lastPlayedAt else { continue }
            if let synced = lastSynced[playlist.name], saved <= synced { continue }
            let position = SyncedPosition(
                chapterIndex: playlist.currentChapterIndex,
                position: playlist.positionSeconds,
                finishedChapterIDs: playlist.finishedChapterIDs,
                updatedAt: saved
            )
            guard let data = try? position.encoded() else { continue }
            store.set(data, forKey: SyncedPosition.key(forPlaylist: playlist.name))
            lastSynced[playlist.name] = saved
        }
    }

    /// Applies positions from other devices that are newer than this device's.
    private func pull(keys: [String]) {
        guard let playlists = try? context.fetch(FetchDescriptor<PlaylistRecord>()) else { return }
        for key in keys {
            guard let name = SyncedPosition.playlistName(forKey: key),
                  let data = store.data(forKey: key),
                  let remote = SyncedPosition.decode(data) else { continue }
            for playlist in playlists where playlist.name == name && remote.isNewer(than: playlist.lastPlayedAt) {
                playlist.currentChapterIndex = remote.chapterIndex
                playlist.positionSeconds = remote.position
                playlist.finishedChapterIDs = remote.mergedFinished(with: playlist.finishedChapterIDs)
                playlist.lastPlayedAt = remote.updatedAt
                lastSynced[name] = remote.updatedAt
            }
        }
        try? context.save()
    }
}
