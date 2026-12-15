import Foundation

/// A chapter inside one audio file, as embedded in many .m4b audiobooks and some podcasts.
public struct EpisodeMarker: Equatable, Sendable, Identifiable {
    public let title: String
    public let start: TimeInterval
    public var id: TimeInterval { start }

    public init(title: String, start: TimeInterval) {
        self.title = title
        self.start = start
    }
}

public enum EpisodeMarkers {
    /// Sorted by start, without duplicates and without a lone marker (one chapter says nothing).
    /// Untitled markers get "Part 1", "Part 2"…
    public static func cleaned(_ markers: [EpisodeMarker]) -> [EpisodeMarker] {
        var seen = Set<TimeInterval>()
        let sorted = markers.sorted { $0.start < $1.start }.filter { seen.insert($0.start).inserted }
        guard sorted.count > 1 else { return [] }
        return sorted.enumerated().map { index, marker in
            let title = marker.title.trimmingCharacters(in: .whitespacesAndNewlines)
            return EpisodeMarker(title: title.isEmpty ? "Part \(index + 1)" : title, start: marker.start)
        }
    }

    /// The index of the marker playing at `time`, or nil before the first one.
    public static func current(in markers: [EpisodeMarker], at time: TimeInterval) -> Int? {
        markers.lastIndex { $0.start <= time + 0.25 }
    }
}
