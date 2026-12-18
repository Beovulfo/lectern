import CryptoKit
import Foundation

/// The AI connector (connector/ in the repo): what Lectern sends for a playlist the person shares
/// with "Share with AI", and the chapter changes Claude or ChatGPT send back.
///
/// Only text travels: titles, durations, topics, transcripts and the text of notes. Audio,
/// including voice-note recordings, never leaves the iPhone.
public enum Connector {
    /// The server's limits on one playlist (see connector/src/store.ts). Lectern trims to them
    /// rather than fail the whole upload.
    public static let maxEpisodesPerPlaylist = 50
    public static let maxTopics = 200
    public static let maxTopicTitle = 120
    public static let maxNotes = 500

    /// An episode's ID on the server: the playlist's ID, then the episode's path in the playlist.
    /// The server only accepts IDs that start with their playlist's ID.
    public static func episodeID(playlistID: String, chapterID: String) -> String {
        "\(playlistID):\(chapterID)"
    }

    /// The chapter ID back from an episode ID, if it belongs to this playlist.
    public static func chapterID(fromEpisodeID episodeID: String, playlistID: String) -> String? {
        let prefix = "\(playlistID):"
        guard episodeID.hasPrefix(prefix) else { return nil }
        return String(episodeID.dropFirst(prefix.count))
    }

    /// A new playlist ID, made once when a playlist is first shared and kept from then on.
    public static func newPlaylistID() -> String {
        "pl_" + UUID().uuidString.lowercased().replacingOccurrences(of: "-", with: "")
    }
}

/// One shared playlist, as uploaded (PUT /app/playlists/{id}).
public struct ConnectorPlaylistUpload: Encodable, Equatable, Sendable {
    public var name: String
    public var episodes: [ConnectorEpisodeUpload]
    /// Where it sits in the library, from the top.
    public var position: Int?
    /// "automatic", "lectern" or a built-in design's ID.
    public var artwork: String?

    public init(name: String, episodes: [ConnectorEpisodeUpload], position: Int? = nil, artwork: String? = nil) {
        self.name = name
        self.episodes = Array(episodes.prefix(Connector.maxEpisodesPerPlaylist))
        self.position = position
        self.artwork = artwork
    }
}

/// A library order, playing order or artwork the AI chose. Files and folders never move.
public struct ConnectorEdit: Decodable, Equatable, Sendable {
    public enum Kind: String, Decodable, Sendable {
        case playlistOrder = "playlist_order"
        case episodeOrder = "episode_order"
        case artwork
        /// A kind a newer server knows and this app doesn't: acknowledged and skipped.
        case unknown

        public init(from decoder: Decoder) throws {
            self = Kind(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .unknown
        }
    }

    public let changeID: String
    public let kind: Kind
    /// The playlist an episode order or artwork is for.
    public let playlistID: String?
    /// For a library order: playlist IDs, top first.
    public let playlistIDs: [String]?
    /// For a playing order: episode IDs, first first.
    public let episodeIDs: [String]?
    public let artwork: String?

    enum CodingKeys: String, CodingKey {
        case kind, artwork
        case changeID = "change_id"
        case playlistID = "playlist_id"
        case playlistIDs = "playlist_ids"
        case episodeIDs = "episode_ids"
    }

    public init(changeID: String, kind: Kind, playlistID: String? = nil, playlistIDs: [String]? = nil,
                episodeIDs: [String]? = nil, artwork: String? = nil) {
        self.changeID = changeID
        self.kind = kind
        self.playlistID = playlistID
        self.playlistIDs = playlistIDs
        self.episodeIDs = episodeIDs
        self.artwork = artwork
    }

    /// Puts `wanted` first, in its order, then the rest of `current` in theirs. Unknown IDs and repeats are dropped.
    public static func reordered(_ current: [String], wanted: [String]) -> [String] {
        let known = Set(current)
        var seen = Set<String>()
        let first = wanted.filter { known.contains($0) && seen.insert($0).inserted }
        return first + current.filter { !seen.contains($0) }
    }
}

public struct ConnectorTopic: Codable, Equatable, Sendable {
    public let start: Double
    public let title: String

    public init(start: Double, title: String) {
        self.start = start
        self.title = title
    }
}

public struct ConnectorCue: Encodable, Equatable, Sendable {
    public let start: Double
    public let end: Double
    public let text: String
}

public struct ConnectorNote: Encodable, Equatable, Sendable {
    public let seconds: Double
    public let kind: String
    public let text: String
    public let prompt: String?

    enum CodingKeys: String, CodingKey {
        case kind, text, prompt
        case seconds = "at"
    }
}

public struct ConnectorEpisodeUpload: Encodable, Equatable, Sendable {
    public let id: String
    public let title: String
    /// The file's title, sent only when the episode was given another name in Lectern.
    public let fileTitle: String?
    public let section: String
    public let duration: Double
    public let chapters: [ConnectorTopic]
    public let chaptersVersion: Int
    public let transcript: [ConnectorCue]
    /// "missing": no transcript yet, so the AI is told to open Lectern to finish one.
    public let transcriptStatus: String
    public let notes: [ConnectorNote]
    /// What "Evaluate My Answers with AI" would send for this episode (same prompt), if it has Recall answers.
    public let recallSession: String?
    /// What "Send My Notes to AI" would send for this episode (same prompt), if it has notes.
    public let notesSession: String?

    enum CodingKeys: String, CodingKey {
        case id, title, section, duration, chapters, transcript, notes
        case fileTitle = "file_title"
        case chaptersVersion = "chapters_version"
        case transcriptStatus = "transcript_status"
        case recallSession = "recall_session"
        case notesSession = "notes_session"
    }

    /// Builds an episode from what Lectern has on the iPhone.
    /// - Parameters:
    ///   - notes: the episode's notes file entries; bookmarks go as "bookmark"; untranscribed recordings are left out.
    ///   - answers: Recall and Lectern-mode answers, to label which notes answered a pause.
    ///   - playlist: the playlist's name, for the study-session text (same as the in-app export).
    public init(playlistID: String, chapter: Chapter, chapterID: String, duration: TimeInterval,
                topics: [EpisodeMarker], version: Int, cues: [TranscriptCue],
                notes: [VoiceNoteEntry], answers: [QuizSession.Answer], playlist: String? = nil) {
        id = Connector.episodeID(playlistID: playlistID, chapterID: chapterID)
        title = String(chapter.displayTitle.prefix(300))
        fileTitle = chapter.customTitle == nil ? nil : String(chapter.fileTitle.prefix(300))
        section = String((chapter.sectionTitle ?? "").prefix(300))
        self.duration = max(duration, 1)
        chapters = ConnectorEpisodeUpload.topics(topics, duration: duration)
        let episode = Quiz.Episode(title: chapter.displayTitle, topics: topics, cues: cues, duration: duration, answers: [:])
        recallSession = Quiz.studySession(.quiz, of: episode, notes: notes, answers: answers, playlist: playlist)
        notesSession = Quiz.studySession(.notes, of: episode, notes: notes, answers: answers, playlist: playlist)
        chaptersVersion = version
        transcript = cues.map {
            ConnectorCue(start: max($0.start, 0), end: max($0.end, $0.start, 0), text: String($0.text.prefix(5_000)))
        }
        transcriptStatus = cues.isEmpty ? "missing" : "ready"
        let answerKinds = Dictionary(answers.map { ($0.noteID, $0.kind) }, uniquingKeysWith: { first, _ in first })
        self.notes = notes
            .compactMap { entry -> ConnectorNote? in
                if entry.isBookmark {
                    return ConnectorNote(seconds: max(entry.position, 0), kind: "bookmark", text: "", prompt: nil)
                }
                guard let text = entry.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
                let prompt: String? = switch answerKinds[entry.id] {
                case .quiz: Quiz.question
                case .notes: Quiz.notesQuestion
                case .off, nil: nil
                }
                return ConnectorNote(seconds: max(entry.position, 0), kind: prompt == nil ? "note" : "answer",
                            text: String(text.prefix(5_000)), prompt: prompt)
            }
            .sorted { $0.seconds < $1.seconds }
            .prefix(Connector.maxNotes)
            .map { $0 }
    }

    /// Topics as the server accepts them: inside the episode, titled, at most 200, titles cut to 120.
    static func topics(_ topics: [EpisodeMarker], duration: TimeInterval) -> [ConnectorTopic] {
        topics
            .filter { $0.start >= 0 && (duration <= 0 || $0.start < duration) }
            .compactMap { marker in
                let title = marker.title.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !title.isEmpty else { return nil }
                return ConnectorTopic(start: marker.start, title: String(title.prefix(Connector.maxTopicTitle)))
            }
            .prefix(Connector.maxTopics)
            .map { $0 }
    }
}

/// Chapters Claude or ChatGPT saved, waiting for the iPhone (GET /app/changes).
public struct ConnectorChange: Decodable, Equatable, Sendable {
    public let episodeID: String
    public let playlistID: String
    /// The version Lectern had when the AI read it. Applied only if Lectern still has that one.
    public let baseVersion: Int
    public let version: Int
    public let chapters: [ConnectorTopic]

    enum CodingKeys: String, CodingKey {
        case chapters, version
        case episodeID = "episode_id"
        case playlistID = "playlist_id"
        case baseVersion = "base_version"
    }

    public init(episodeID: String, playlistID: String, baseVersion: Int, version: Int,
                chapters: [ConnectorTopic]) {
        self.episodeID = episodeID
        self.playlistID = playlistID
        self.baseVersion = baseVersion
        self.version = version
        self.chapters = chapters
    }

    public var markers: [EpisodeMarker] { chapters.map { EpisodeMarker(title: $0.title, start: $0.start) } }
}

/// A new name the AI gave a playlist or an episode. Lectern shows it; files and folders keep their names.
public struct ConnectorRename: Decodable, Equatable, Sendable {
    public enum Kind: String, Decodable, Sendable { case playlist, episode }

    public let changeID: String
    public let kind: Kind
    public let playlistID: String
    /// Set for an episode.
    public let episodeID: String?
    /// For an episode, empty means: show the file's title again.
    public let name: String

    enum CodingKeys: String, CodingKey {
        case kind, name
        case changeID = "change_id"
        case playlistID = "playlist_id"
        case episodeID = "episode_id"
    }

    public init(changeID: String, kind: Kind, playlistID: String, episodeID: String?, name: String) {
        self.changeID = changeID
        self.kind = kind
        self.playlistID = playlistID
        self.episodeID = episodeID
        self.name = name
    }
}

/// The version of each shared episode's topics, as Lectern last told the server. Kept on the
/// iPhone. A version goes up when the topics change on the iPhone, so the AI never overwrites
/// topics it hasn't seen, and an AI change is applied only on top of the topics it read.
public struct ConnectorVersionBook: Codable, Equatable, Sendable {
    public struct Entry: Codable, Equatable, Sendable {
        public var version: Int
        public var fingerprint: String
    }

    public private(set) var entries: [String: Entry] = [:]

    public init(entries: [String: Entry] = [:]) {
        self.entries = entries
    }

    /// The version to upload for these topics: the same as last time if they haven't changed,
    /// one more if they have (the person made new ones in Lectern).
    public mutating func version(for episodeID: String, topics: [EpisodeMarker]) -> Int {
        let fingerprint = Self.fingerprint(topics)
        guard var entry = entries[episodeID] else {
            entries[episodeID] = Entry(version: 0, fingerprint: fingerprint)
            return 0
        }
        if entry.fingerprint != fingerprint {
            entry.version += 1
            entry.fingerprint = fingerprint
            entries[episodeID] = entry
        }
        return entry.version
    }

    public enum Decision: Equatable, Sendable {
        /// Save the AI's topics.
        case apply
        /// Already saved (an earlier pick-up): just confirm it to the server.
        case alreadyApplied
        /// The person changed the topics on the iPhone after the AI read them: keep theirs.
        case keepLocal
    }

    /// Whether an AI change can be saved over the topics the episode has now.
    public func decision(for change: ConnectorChange, currentTopics: [EpisodeMarker]) -> Decision {
        let fingerprint = Self.fingerprint(currentTopics)
        guard let entry = entries[change.episodeID] else {
            // Never uploaded from this iPhone: only safe if it has no topics of its own.
            return currentTopics.isEmpty ? .apply : .keepLocal
        }
        if entry.version >= change.version, fingerprint == Self.fingerprint(change.markers) { return .alreadyApplied }
        if entry.fingerprint != fingerprint { return .keepLocal }
        return entry.version <= change.baseVersion ? .apply : .keepLocal
    }

    /// After saving an AI change: the episode is at its version, with its topics.
    public mutating func applied(_ change: ConnectorChange) {
        entries[change.episodeID] = Entry(version: change.version, fingerprint: Self.fingerprint(change.markers))
    }

    /// Forgets a playlist's episodes when it stops being shared.
    public mutating func forget(playlistID: String) {
        entries = entries.filter { !$0.key.hasPrefix("\(playlistID):") }
    }

    static func fingerprint(_ topics: [EpisodeMarker]) -> String {
        let text = topics
            .map { "\(String(format: "%.3f", $0.start))|\($0.title.trimmingCharacters(in: .whitespacesAndNewlines))" }
            .joined(separator: "\n")
        return SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
