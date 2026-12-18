import Foundation

/// Topic anchors: the topics inside one episode, each with a start time and a title.
/// They come from an `Episode.chapters.vtt` next to the audio (written by the person, their AI,
/// a podcast feed or, later, Lectern itself), or from chapters embedded in the audio file.
/// They are `EpisodeMarker`s, so everything that shows embedded chapters shows topics too.
public enum TopicFile {
    /// "Episode.mp3" -> "Episode.chapters.vtt", in the same folder.
    public static func sidecarURL(forEpisodeAt url: URL) -> URL {
        url.deletingPathExtension().appendingPathExtension("chapters").appendingPathExtension("vtt")
    }

    /// Reads topics from WebVTT, and forgivingly from the plain lists AI apps often answer with
    /// instead ("00:01:39 The three types of evals", "[1:39] - Evals", "1. 01:39 Evals").
    /// Code fences and a "WEBVTT" header are ignored. Fewer than two topics gives none.
    public static func parse(_ contents: String) -> [EpisodeMarker] {
        let lines = contents
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("```") }
        let cues = TranscriptParser.parse(lines.joined(separator: "\n"))
        if cues.count > 1 {
            return EpisodeMarkers.cleaned(cues.map { EpisodeMarker(title: cleanTitle($0.text), start: $0.start) })
        }
        return EpisodeMarkers.cleaned(lines.compactMap(parseListLine))
    }

    /// Podcasting 2.0 chapters (`<podcast:chapters type="application/json+chapters">`).
    /// Chapters marked `"toc": false` are links or images, not topics, so they are left out.
    public static func parseJSONChapters(_ data: Data) -> [EpisodeMarker] {
        struct File: Decodable { let chapters: [Item] }
        struct Item: Decodable {
            let startTime: Double
            let title: String?
            let toc: Bool?
        }
        guard let file = try? JSONDecoder().decode(File.self, from: data) else { return [] }
        return EpisodeMarkers.cleaned(file.chapters.filter { $0.toc != false }.map {
            EpisodeMarker(title: $0.title ?? "", start: max($0.startTime, 0))
        })
    }

    /// The topics as a WebVTT file: each topic runs until the next one starts, the last one to the
    /// end of the episode (or an hour later when its length is unknown).
    public static func webVTT(_ markers: [EpisodeMarker], duration: TimeInterval? = nil) -> String {
        var lines = ["WEBVTT", ""]
        for (index, marker) in markers.enumerated() {
            let end = index + 1 < markers.count
                ? markers[index + 1].start
                : (duration.flatMap { $0 > marker.start ? $0 : nil } ?? marker.start + 3600)
            lines += [
                "\(TranscriptBuilder.timestamp(marker.start)) --> \(TranscriptBuilder.timestamp(end))",
                marker.title.replacingOccurrences(of: "\n", with: " "),
                "",
            ]
        }
        return lines.joined(separator: "\n")
    }

    // MARK: Plain lists

    /// An optional bullet or number, a time (maybe in brackets), an optional separator, the title.
    private static let listPattern = #"^\s*(?:[-*•]|\d+[.)])?\s*"#
        + #"\[?\(?((?:\d{1,2}:)?\d{1,2}:\d{2}(?:[.,]\d{1,3})?)\]?\)?\s*(?:[-–—:|]\s*)?(.+)$"#

    private static func parseListLine(_ line: String) -> EpisodeMarker? {
        let range = NSRange(line.startIndex..., in: line)
        guard let match = (try? NSRegularExpression(pattern: listPattern))?.firstMatch(in: line, range: range),
              let timeRange = Range(match.range(at: 1), in: line),
              let titleRange = Range(match.range(at: 2), in: line),
              let start = TranscriptParser.parseTimestamp(String(line[timeRange]))
        else { return nil }
        let title = cleanTitle(String(line[titleRange]))
        return title.isEmpty ? nil : EpisodeMarker(title: title, start: start)
    }

    /// Without markdown bold and surrounding quotes.
    private static func cleanTitle(_ raw: String) -> String {
        raw.replacingOccurrences(of: "**", with: "")
            .trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: "\"“”")))
    }
}

/// Moving between topics, the way previous and next work for tracks.
public enum TopicNavigation {
    /// The topic playing at `time`, with how far into it and how long it is.
    public struct Position: Equatable, Sendable {
        public let index: Int
        public let start: TimeInterval
        public let end: TimeInterval

        public func timeLeft(at time: TimeInterval) -> TimeInterval { max(end - time, 0) }
        public func fraction(at time: TimeInterval) -> Double {
            end > start ? min(max((time - start) / (end - start), 0), 1) : 0
        }
    }

    public static func position(in markers: [EpisodeMarker], at time: TimeInterval,
                                duration: TimeInterval) -> Position? {
        guard let index = EpisodeMarkers.current(in: markers, at: time) else { return nil }
        let end = index + 1 < markers.count ? markers[index + 1].start : max(duration, markers[index].start)
        return Position(index: index, start: markers[index].start, end: end)
    }

    /// Back to the start of this topic; in its first 3 seconds, to the one before. Before the first
    /// topic, to 0.
    public static func replayTarget(in markers: [EpisodeMarker], at time: TimeInterval) -> TimeInterval {
        guard let index = EpisodeMarkers.current(in: markers, at: time) else { return 0 }
        if time - markers[index].start < 3, index > 0 { return markers[index - 1].start }
        return markers[index].start
    }

    /// The start of the next topic, or nil in the last one.
    public static func nextTarget(in markers: [EpisodeMarker], at time: TimeInterval) -> TimeInterval? {
        markers.first { $0.start > time + 0.25 }?.start
    }
}

/// The prompt for making topics with any AI app from an episode's transcript.
public enum TopicPrompt {
    public static let instructions = """
    Split this podcast transcript into its main chapters, so a student can jump straight to each one.
    Give 4 to 12 chapters. Each starts where the speaker moves on to something new.
    Give each a short title (2 to 6 words) in the language of the transcript.
    Answer with a WebVTT file only, nothing before or after it, like this:

    WEBVTT

    00:00:00.000 --> 00:01:39.000
    Why cramming feels good

    00:01:39.000 --> 00:04:10.000
    Blocked vs interleaved practice
    """

    /// The prompt followed by the transcript, one timed line per cue: "[01:39] text".
    public static func text(episodeTitle: String, cues: [TranscriptCue]) -> String {
        let transcript = cues.map { "[\(clock($0.start))] \($0.text)" }.joined(separator: "\n")
        return "\(instructions)\n\nEpisode: \(episodeTitle)\n\nTranscript:\n\(transcript)\n"
    }

    /// "1:39" or "1:02:05".
    static func clock(_ time: TimeInterval) -> String {
        let seconds = Int(time.rounded(.down))
        let hours = seconds / 3600, minutes = seconds / 60 % 60, rest = seconds % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, rest)
            : String(format: "%d:%02d", minutes, rest)
    }
}
