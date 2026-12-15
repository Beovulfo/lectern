import Foundation

/// One timed line of a transcript.
public struct TranscriptCue: Equatable, Sendable {
    public let start: TimeInterval
    public let end: TimeInterval
    public let text: String

    public init(start: TimeInterval, end: TimeInterval, text: String) {
        self.start = start
        self.end = end
        self.text = text
    }
}

/// Parses SubRip (.srt) and WebVTT (.vtt) transcripts. Groundwork for topic anchors (v2).
public enum TranscriptParser {
    public static func parse(_ contents: String) -> [TranscriptCue] {
        let normalized = contents
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        return normalized
            .components(separatedBy: "\n\n")
            .compactMap(parseBlock)
    }

    private static func parseBlock(_ block: String) -> TranscriptCue? {
        let lines = block.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        guard let timingIndex = lines.firstIndex(where: { $0.contains("-->") }) else { return nil }
        let parts = lines[timingIndex].components(separatedBy: "-->")
        guard parts.count == 2,
              let start = parseTimestamp(parts[0]),
              // A WebVTT end time may be followed by cue settings: "00:05.000 align:start".
              let end = parseTimestamp(parts[1].split(separator: " ").first.map(String.init) ?? "")
        else { return nil }
        let text = lines[(timingIndex + 1)...].joined(separator: " ")
        guard !text.isEmpty else { return nil }
        return TranscriptCue(start: start, end: end, text: text)
    }

    /// Accepts "hh:mm:ss,mmm", "hh:mm:ss.mmm" and "mm:ss.mmm".
    public static func parseTimestamp(_ raw: String) -> TimeInterval? {
        let value = raw.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        let fields = value.split(separator: ":")
        guard (2...3).contains(fields.count) else { return nil }
        var total: TimeInterval = 0
        for field in fields {
            guard let number = TimeInterval(field) else { return nil }
            total = total * 60 + number
        }
        return total
    }
}
