import Foundation

/// Studying with topics: flags kept per topic, and moving along the topic map.
public enum TopicStudy {
    /// A topic's id in a playlist: its chapter and its start in whole seconds ("Part 1/01 Recall.mp3#99").
    /// Topics made again with the same start keep their flag.
    public static func key(chapterID: String, topic: EpisodeMarker) -> String {
        "\(chapterID)#\(Int(topic.start.rounded()))"
    }

    /// Where to go after browsing the topic map: letting go in the topic that was playing changes
    /// nothing (nil), so a stray touch or a change of mind never moves playback; letting go in
    /// another topic starts that topic. `pieceStarts` are the bar's pieces, from 0.
    public static func releaseTarget(playingAt time: TimeInterval, releasedAt position: TimeInterval,
                                     pieceStarts: [TimeInterval]) -> TimeInterval? {
        func piece(_ moment: TimeInterval) -> Int { pieceStarts.lastIndex { $0 <= moment + 0.25 } ?? 0 }
        let target = piece(position)
        guard target != piece(time), pieceStarts.indices.contains(target) else { return nil }
        return pieceStarts[target]
    }
}
