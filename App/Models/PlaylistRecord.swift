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
    /// Shown on the library card; filled in when the playlist is opened and as it plays.
    var chapterCount: Int = 0
    var currentSectionTitle: String?
    /// Episode order set in Edit, by path in the folder; empty keeps the folder's own order.
    var chapterOrder: [String] = []
    /// Episodes removed in Edit. The files stay in the folder.
    var hiddenChapters: [String] = []
    /// Keeps every episode downloaded from iCloud, so the playlist plays offline (in the car, on a plane).
    var keepDownloaded = false

    init(name: String, bookmarkData: Data) {
        self.name = name
        self.bookmarkData = bookmarkData
        self.currentChapterIndex = 0
        self.positionSeconds = 0
        self.finishedChapterIDs = []
        self.addedAt = .now
    }
}
