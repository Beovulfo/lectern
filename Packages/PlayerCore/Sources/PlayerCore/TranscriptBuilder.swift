import Foundation

/// A word, or a few words, with the time they were spoken.
public struct TimedWord: Equatable, Sendable {
    public let text: String
    public let start: TimeInterval
    public let end: TimeInterval

    public init(text: String, start: TimeInterval, end: TimeInterval) {
        self.text = text
        self.start = start
        self.end = end
    }
}

/// Turns recognised speech into transcript lines and a WebVTT file.
public enum TranscriptBuilder {
    /// Spreads the words of `text` over `start…end` by their length, for speech that came
    /// back with one time range for a whole phrase.
    public static func words(in text: String, from start: TimeInterval, to end: TimeInterval) -> [TimedWord] {
        let parts = text.split(whereSeparator: \.isWhitespace).map(String.init)
        let total = Double(parts.reduce(0) { $0 + $1.count })
        guard total > 0, end > start else { return [] }
        var cursor = start
        return parts.map { part in
            let length = (end - start) * Double(part.count) / total
            defer { cursor += length }
            return TimedWord(text: part, start: cursor, end: cursor + length)
        }
    }

    /// Groups words into lines of at most `maxCharacters`, starting a new line after a long
    /// pause or, once a line is half full, after the end of a sentence.
    public static func cues(from words: [TimedWord], maxCharacters: Int = 84,
                            maxPause: TimeInterval = 1.2) -> [TranscriptCue] {
        var cues: [TranscriptCue] = []
        var line: [TimedWord] = []
        var length = 0

        func flush() {
            guard let first = line.first, let last = line.last else { return }
            cues.append(TranscriptCue(start: first.start, end: last.end, text: line.map(\.text).joined(separator: " ")))
            line = []
            length = 0
        }

        for word in words where !word.text.isEmpty {
            if let last = line.last {
                let tooLong = length + 1 + word.text.count > maxCharacters
                let paused = word.start - last.end > maxPause
                let sentenceEnded = last.text.last.map { ".?!".contains($0) } ?? false
                if tooLong || paused || (sentenceEnded && length >= maxCharacters / 2) { flush() }
            }
            length += (line.isEmpty ? 0 : 1) + word.text.count
            line.append(word)
        }
        flush()
        return cues
    }

    /// The line being spoken at `time`, or the last one before it during a pause; nil before the first.
    public static func index(in cues: [TranscriptCue], at time: TimeInterval) -> Int? {
        cues.lastIndex { $0.start <= time }
    }

    /// A WebVTT document, readable by `TranscriptParser` and by most players.
    /// `language`, when given, is noted at the top ("NOTE Transcribed by Lectern on iPhone, en-US"),
    /// which players skip.
    public static func webVTT(_ cues: [TranscriptCue], language: String? = nil) -> String {
        let note = language.map { "NOTE \(lecternNote), \($0)\n\n" } ?? ""
        return "WEBVTT\n\n" + note + cues.map { "\(timestamp($0.start)) --> \(timestamp($0.end))\n\($0.text)\n" }
            .joined(separator: "\n")
    }

    static let lecternNote = "Transcribed by Lectern on iPhone"

    /// Whether Lectern made this transcript (only those made from 0.5.2 on say so).
    public static func isMadeByLectern(_ vtt: String) -> Bool {
        vtt.prefix(200).contains(lecternNote)
    }

    /// "01:02:03.450"
    static func timestamp(_ seconds: TimeInterval) -> String {
        let millis = Int((max(seconds, 0) * 1000).rounded())
        return String(format: "%02d:%02d:%02d.%03d", millis / 3_600_000, millis / 60000 % 60, millis / 1000 % 60, millis % 1000)
    }
}
