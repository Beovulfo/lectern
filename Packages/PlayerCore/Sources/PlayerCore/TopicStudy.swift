import Foundation

/// Studying with topics: flags kept per topic, and moving along the topic map.
public enum TopicStudy {
    /// A topic's id in a playlist: its chapter and its start in whole seconds ("Part 1/01 Recall.mp3#99").
    /// Topics made again with the same start keep their flag.
    public static func key(chapterID: String, topic: EpisodeMarker) -> String {
        "\(chapterID)#\(Int(topic.start.rounded()))"
    }

    /// Where a drag along the bar lands: exactly where the finger is, except close to the start of
    /// a chapter, where it sticks to that start so a chapter is easy to begin from its first word.
    /// Cap the snap at five seconds so a long lecture cannot pull a seek back by minutes.
    /// `tolerance` is in seconds (the app turns a few points of bar into seconds).
    public static func dragTarget(_ position: TimeInterval, pieceStarts: [TimeInterval],
                                  tolerance: TimeInterval) -> TimeInterval {
        guard let nearest = pieceStarts.min(by: { abs($0 - position) < abs($1 - position) }),
              abs(nearest - position) <= min(5, tolerance) else { return position }
        return nearest
    }
}
