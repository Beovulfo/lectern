import Foundation

/// Where a playlist was left off, as shared between devices through iCloud.
/// Playlists are matched by folder name, which is the same on every device for an iCloud Drive folder.
public struct SyncedPosition: Codable, Equatable, Sendable {
    public var chapterIndex: Int
    public var position: TimeInterval
    public var finishedChapterIDs: [String]
    public var updatedAt: Date

    public init(chapterIndex: Int, position: TimeInterval, finishedChapterIDs: [String], updatedAt: Date) {
        self.chapterIndex = chapterIndex
        self.position = position
        self.finishedChapterIDs = finishedChapterIDs
        self.updatedAt = updatedAt
    }

    /// The iCloud key for a playlist folder name.
    public static func key(forPlaylist name: String) -> String { "position." + name }

    /// The playlist name in an iCloud key, or nil for other keys.
    public static func playlistName(forKey key: String) -> String? {
        key.hasPrefix("position.") ? String(key.dropFirst("position.".count)) : nil
    }

    /// Whether this remote position should replace a local one last saved at `localUpdatedAt`.
    /// Ties keep the local one, so two devices never bounce the same position back and forth.
    public func isNewer(than localUpdatedAt: Date?) -> Bool {
        guard let localUpdatedAt else { return true }
        return updatedAt.timeIntervalSince(localUpdatedAt) > 1
    }

    /// The listened chapters to keep when this newer position arrives: the newer device's list
    /// wins, so a chapter marked unlistened on one device is unlistened on the other too.
    public func mergedFinished(with local: [String]) -> [String] {
        finishedChapterIDs
    }

    public func encoded() throws -> Data { try JSONEncoder().encode(self) }

    public static func decode(_ data: Data) -> SyncedPosition? { try? JSONDecoder().decode(Self.self, from: data) }
}
