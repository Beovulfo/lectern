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

    /// Finished chapters from both sides, so finishing on one device never un-finishes on another.
    public func mergedFinished(with local: [String]) -> [String] {
        var seen = Set(local)
        return local + finishedChapterIDs.filter { seen.insert($0).inserted }
    }

    public func encoded() throws -> Data { try JSONEncoder().encode(self) }

    public static func decode(_ data: Data) -> SyncedPosition? { try? JSONDecoder().decode(Self.self, from: data) }
}
