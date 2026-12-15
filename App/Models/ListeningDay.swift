import Foundation
import SwiftData

/// Seconds listened on one day, in total and per playlist. Kept on the phone only.
@Model
final class ListeningDay {
    /// Start of the day in the phone's calendar.
    @Attribute(.unique) var day: Date
    var seconds: Double
    /// Seconds per playlist name.
    var secondsByPlaylist: [String: Double]
    /// Chapters played to the end on this day.
    var chaptersFinished: Int

    init(day: Date) {
        self.day = day
        self.seconds = 0
        self.secondsByPlaylist = [:]
        self.chaptersFinished = 0
    }
}
