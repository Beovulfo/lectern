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
    /// Chapters listened: played to 95% or marked by hand. Paths in the folder, like the other chapter lists.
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
    /// The chapters as last loaded, in play order without the hidden ones: for the library card's
    /// "5 of 12 listened" without opening the folder.
    var chapterIDs: [String] = []
    /// Where each started chapter was left, in seconds, to resume it. Listened chapters have none.
    var chapterPositions: [String: Double] = [:]
    /// The share of each started chapter played when it was left (0 to 1), for its progress ring.
    var chapterFractions: [String: Double] = [:]
    /// Chapters flagged to hear again before an exam or interview.
    var flaggedChapterIDs: [String] = []
    /// Topics flagged to review, like chapters; see `TopicStudy.key`.
    var flaggedTopics: [String] = []
    /// Names given to episodes in Lectern (by the AI connector), by chapter ID. Files keep their names.
    var episodeTitles: [String: String] = [:]
    /// Its place in the library, from the top, once the library was sorted (by the AI connector).
    /// nil: newer than that sort, so it shows at the top, newest first.
    var libraryPosition: Int?
    /// A combined playlist's section names, one per folder, the first for `bookmarkData`.
    /// Empty for an ordinary one-folder playlist, whose chapter ids have no section in front.
    var sourceKeys: [String] = []
    /// A combined playlist's other folders, after `bookmarkData`, in the order of `sourceKeys`.
    var extraBookmarks: [Data] = []
    /// The artwork chosen in Edit; see `artwork`. Empty uses the folder's cover.
    var artworkStyle: String = ""
    /// A picture chosen from Photos, made small (about 600 points) before it is saved.
    @Attribute(.externalStorage) var artworkPhoto: Data?
    /// The playlist's ID on the AI connector, made the first time it is shared and kept after.
    var connectorID: String = ""
    /// "Share with AI": Claude or ChatGPT can read this playlist and add topics to it.
    var sharedWithAI = false

    init(name: String, bookmarkData: Data) {
        self.name = name
        self.bookmarkData = bookmarkData
        self.currentChapterIndex = 0
        self.positionSeconds = 0
        self.finishedChapterIDs = []
        self.addedAt = .now
    }
}
