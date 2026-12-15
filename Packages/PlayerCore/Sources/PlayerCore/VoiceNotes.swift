import Foundation

/// A voice note taken while listening, stored in the playlist folder next to its episode.
public struct VoiceNoteEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let createdAt: Date
    /// Where in the episode the note was taken, in seconds.
    public let position: TimeInterval
    public let duration: TimeInterval
    /// The recording's path relative to the playlist folder, such as "Lectern Notes/<id>.m4a".
    public let audioPath: String
    /// The transcript; nil while transcribing or when there is none.
    public var text: String?
    public var isTranscribing: Bool

    public init(id: String = UUID().uuidString, createdAt: Date = .now, position: TimeInterval,
                duration: TimeInterval, audioPath: String, text: String? = nil, isTranscribing: Bool = true) {
        self.id = id
        self.createdAt = createdAt
        self.position = position
        self.duration = duration
        self.audioPath = audioPath
        self.text = text
        self.isTranscribing = isTranscribing
    }

    /// A bookmark is a note without a recording: just a marked moment.
    public var isBookmark: Bool { audioPath.isEmpty }

    public static func bookmark(at position: TimeInterval, createdAt: Date = .now) -> VoiceNoteEntry {
        VoiceNoteEntry(createdAt: createdAt, position: position, duration: 0, audioPath: "", isTranscribing: false)
    }
}

/// Reads and writes an episode's notes file: `Episode.notes.md`, next to `Episode.mp3`.
///
/// The file is plain Markdown people can read in any app, with each note's details in an
/// HTML comment so Lectern can read it back. Notes are only ever added: a new listening
/// session appends to the file and never replaces earlier notes.
///
///     # Notes: 03 Memory
///
///     ## 15 Dec 2026, 09:31 · at 12:34
///     <!-- lectern-note {"audio":"Lectern Notes/….m4a","created":"2026-12-15T09:31:02Z",
///          "duration":8.1,"id":"…","position":754.2} -->   (on one line in the file)
///     Ask about the forgetting curve.
public enum NotesDocument {
    /// Recordings live in this subfolder of the playlist folder. It is never scanned for chapters.
    public static let audioFolder = "Lectern Notes"

    static let transcribingMarker = "_Transcribing…_"
    static let noTranscriptMarker = "_Voice note, no transcript._"
    static let bookmarkMarker = "_Bookmark._"
    static let commentPrefix = "<!-- lectern-note "
    static let commentSuffix = " -->"

    /// "Part 1/03 Memory.mp3" → "Part 1/03 Memory.notes.md"
    public static func path(forChapterPath chapterPath: String) -> String {
        (chapterPath as NSString).deletingPathExtension + ".notes.md"
    }

    /// The file's text with `entry` added at the end. Creates the heading for a new file.
    public static func appending(_ entry: VoiceNoteEntry, to existing: String?, chapterTitle: String) -> String {
        var text = existing ?? "# Notes: \(chapterTitle)\n"
        if !text.hasSuffix("\n") { text += "\n" }
        return text + "\n" + render(entry)
    }

    /// The file's text with one note's transcript filled in.
    public static func settingText(_ transcript: String?, forNoteID id: String, in document: String) -> String {
        var notes = parse(document)
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return document }
        notes[index].text = transcript
        notes[index].isTranscribing = false
        return rebuild(document, with: notes)
    }

    /// The file's text without one note.
    public static func removing(noteID id: String, from document: String) -> String {
        rebuild(document, with: parse(document).filter { $0.id != id })
    }

    /// Every note in the file, oldest first. Blocks Lectern didn't write are ignored.
    public static func parse(_ document: String) -> [VoiceNoteEntry] {
        blocks(of: document).compactMap(\.entry)
    }

    // MARK: Rendering

    static func render(_ entry: VoiceNoteEntry) -> String {
        let meta = Meta(id: entry.id, created: entry.createdAt, position: entry.position,
                        duration: entry.duration, audio: entry.audioPath)
        let body: String
        if let text = entry.text, !text.isEmpty {
            body = text
        } else if entry.isBookmark {
            body = bookmarkMarker
        } else {
            body = entry.isTranscribing ? transcribingMarker : noTranscriptMarker
        }
        return "## \(headingDate(entry.createdAt)) · at \(clock(entry.position))\n"
            + commentPrefix + meta.json + commentSuffix + "\n"
            + body + "\n"
    }

    static func clock(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.down))
        let hours = total / 3600, minutes = (total % 3600) / 60, secs = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, secs)
            : String(format: "%d:%02d", minutes, secs)
    }

    static func headingDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year().hour().minute())
    }

    // MARK: Parsing

    private struct Block {
        var lines: [String]
        var entry: VoiceNoteEntry?
    }

    /// Splits the file at "## " headings; the part before the first heading is block 0.
    private static func blocks(of document: String) -> [Block] {
        var blocks: [Block] = [Block(lines: [])]
        for line in document.components(separatedBy: "\n") {
            if line.hasPrefix("## ") { blocks.append(Block(lines: [])) }
            blocks[blocks.count - 1].lines.append(line)
        }
        return blocks.map { block in
            var block = block
            block.entry = entry(from: block.lines)
            return block
        }
    }

    private static func entry(from lines: [String]) -> VoiceNoteEntry? {
        guard let metaIndex = lines.firstIndex(where: { $0.hasPrefix(commentPrefix) && $0.hasSuffix(commentSuffix) })
        else { return nil }
        let json = lines[metaIndex].dropFirst(commentPrefix.count).dropLast(commentSuffix.count)
        guard let meta = Meta(json: String(json)) else { return nil }
        let body = lines[(metaIndex + 1)...]
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let isTranscribing = body == transcribingMarker
        let markers = [transcribingMarker, noTranscriptMarker, bookmarkMarker]
        let text = body.isEmpty || markers.contains(body) ? nil : body
        return VoiceNoteEntry(id: meta.id, createdAt: meta.created, position: meta.position,
                              duration: meta.duration, audioPath: meta.audio,
                              text: text, isTranscribing: isTranscribing)
    }

    /// Keeps the header and any text Lectern didn't write; re-renders Lectern's notes.
    private static func rebuild(_ document: String, with notes: [VoiceNoteEntry]) -> String {
        let byID = Dictionary(notes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let parts: [String] = blocks(of: document).compactMap { block in
            if let old = block.entry {
                return byID[old.id].map(render)
            }
            let text = block.lines.joined(separator: "\n").trimmingCharacters(in: .newlines)
            return text.isEmpty ? nil : text + "\n"
        }
        return parts.joined(separator: "\n")
    }

    private struct Meta: Codable {
        let id: String
        let created: Date
        let position: TimeInterval
        let duration: TimeInterval
        let audio: String

        init(id: String, created: Date, position: TimeInterval, duration: TimeInterval, audio: String) {
            self.id = id
            self.created = created
            self.position = position
            self.duration = duration
            self.audio = audio
        }

        init?(json: String) {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            guard let data = json.data(using: .utf8),
                  let meta = try? decoder.decode(Meta.self, from: data) else { return nil }
            self = meta
        }

        var json: String {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            return (try? encoder.encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        }
    }
}
