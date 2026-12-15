import Foundation
import SwiftData

/// A folder the user added, with where they left off.
@Model
final class PlaylistRecord {
    var name: String
    /// Security-scoped bookmark to the folder, so access survives app restarts.
    var bookmarkData: Data
    var currentChapterIndex: Int
    var positionSeconds: Double
    /// File names of chapters played to the end.
    var finishedChapterIDs: [String]
    var addedAt: Date
    var lastPlayedAt: Date?

    init(name: String, bookmarkData: Data) {
        self.name = name
        self.bookmarkData = bookmarkData
        self.currentChapterIndex = 0
        self.positionSeconds = 0
        self.finishedChapterIDs = []
        self.addedAt = .now
    }
}
