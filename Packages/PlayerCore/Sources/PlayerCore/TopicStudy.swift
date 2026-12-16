import Foundation

/// Studying with topics: which ones are covered, playing only the flagged ones, and the outline.
public enum TopicStudy {
    /// A topic's id in a playlist: its chapter and its start in whole seconds ("Part 1/01 Recall.mp3#99").
    /// Topics made again with the same start keep their state.
    public static func key(chapterID: String, topic: EpisodeMarker) -> String {
        "\(chapterID)#\(Int(topic.start.rounded()))"
    }

    /// A topic's span: from its start to the next topic's start, or to the end of the episode.
    public static func span(of index: Int, in topics: [EpisodeMarker], duration: TimeInterval) -> Range<TimeInterval> {
        let start = topics[index].start
        let end = index + 1 < topics.count ? topics[index + 1].start : max(duration, start + 0.001)
        return start..<max(end, start + 0.001)
    }

    /// The topic whose end playback just passed, playing on from `before` to `after`.
    /// A jump (a seek, or more than 3 s at once) covers nothing: only listening does.
    public static func finished(from before: TimeInterval, to after: TimeInterval,
                                in topics: [EpisodeMarker], duration: TimeInterval) -> Int? {
        guard after > before, after - before <= 3, topics.count > 1 else { return nil }
        return topics.indices.last { index in
            let end = span(of: index, in: topics, duration: duration).upperBound
            // The last topic counts as done a little before the very end, like a listened chapter.
            let mark = index == topics.count - 1 ? min(end, max(duration * 0.95, topics[index].start)) : end
            return before < mark && after >= mark
        }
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

    /// What to do while playing only some topics, at `time`: carry on, jump to the next one, or stop.
    public enum RunStep: Equatable, Sendable {
        case carryOn
        case jump(to: TimeInterval)
        case finished
    }

    public static func step(in run: [Range<TimeInterval>], at time: TimeInterval) -> RunStep {
        guard !run.isEmpty else { return .carryOn }
        if run.contains(where: { $0.contains(time) }) { return .carryOn }
        if let next = run.first(where: { $0.lowerBound > time }) { return .jump(to: next.lowerBound) }
        return .finished
    }

    /// The spans of the given topics, in order, joined where they touch.
    public static func run(of indices: [Int], in topics: [EpisodeMarker], duration: TimeInterval) -> [Range<TimeInterval>] {
        var spans: [Range<TimeInterval>] = []
        for index in Set(indices).sorted() where topics.indices.contains(index) {
            let span = span(of: index, in: topics, duration: duration)
            if let last = spans.last, abs(last.upperBound - span.lowerBound) < 0.01 {
                spans[spans.count - 1] = last.lowerBound..<span.upperBound
            } else {
                spans.append(span)
            }
        }
        return spans
    }

    /// For each topic, the indices of the items (notes, bookmarks) whose position falls in it.
    /// Items before the first topic go with the first.
    public static func group(positions: [TimeInterval], in topics: [EpisodeMarker]) -> [Int: [Int]] {
        var groups: [Int: [Int]] = [:]
        for (item, position) in positions.enumerated() {
            let topic = EpisodeMarkers.current(in: topics, at: position) ?? 0
            groups[topic, default: []].append(item)
        }
        return groups
    }

    /// A note or bookmark, for the outline.
    public struct OutlineItem: Equatable, Sendable {
        public let position: TimeInterval
        public let text: String?
        public let isBookmark: Bool

        public init(position: TimeInterval, text: String?, isBookmark: Bool) {
            self.position = position
            self.text = text
            self.isBookmark = isBookmark
        }
    }

    /// The episode as a revision sheet: each topic with its time, whether it is covered or flagged,
    /// and the person's notes and bookmarks under it. Plain text, for Notes or an AI app.
    /// `title` is the episode, then its playlist.
    public static func outline(title: (episode: String, playlist: String), topics: [EpisodeMarker],
                               covered: Set<Int>, flagged: Set<Int>, items: [OutlineItem]) -> String {
        let groups = group(positions: items.map(\.position), in: topics)
        var lines = ["\(title.episode) (\(title.playlist))", "Topics: \(covered.count) of \(topics.count) covered", ""]
        for (index, topic) in topics.enumerated() {
            let mark = flagged.contains(index) ? "⚑ " : covered.contains(index) ? "✓ " : ""
            lines.append("\(index + 1). \(mark)\(topic.title) [\(TopicPrompt.clock(topic.start))]")
            for item in (groups[index] ?? []).map({ items[$0] }).sorted(by: { $0.position < $1.position }) {
                let time = TopicPrompt.clock(item.position)
                if item.isBookmark {
                    lines.append("   • Bookmark at \(time)")
                } else {
                    let text = item.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    lines.append("   • Note at \(time)" + (text.isEmpty ? "" : ": \(text)"))
                }
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }
}
