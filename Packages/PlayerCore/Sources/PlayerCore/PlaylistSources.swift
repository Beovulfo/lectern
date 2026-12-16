import Foundation

/// A playlist made of several folders ("sources"), such as two shows combined into one. Each source
/// plays as a section, and its chapters' ids get the source's key in front: "Better Human/ep1.mp3".
/// A playlist with one source keeps plain ids ("ep1.mp3"), so nothing changes for it.
public enum PlaylistSources {
    /// The id of a chapter at `path` inside the source with `key`.
    public static func chapterID(key: String, path: String) -> String {
        key.isEmpty ? path : "\(key)/\(path)"
    }

    /// Which source a chapter id belongs to, and its path inside that source. `keys` has one entry
    /// per source; a single source with an empty key owns every id.
    public static func locate(_ id: String, keys: [String]) -> (source: Int, path: String)? {
        if keys.count <= 1 { return keys.isEmpty || keys[0].isEmpty ? (0, id) : strip(id, key: keys[0]).map { (0, $0) } }
        // The longest matching key wins, in case one key starts with another ("Talks", "Talks 2").
        let match = keys.enumerated()
            .compactMap { index, key in strip(id, key: key).map { (index, $0, key.count) } }
            .max { $0.2 < $1.2 }
        return match.map { ($0.0, $0.1) }
    }

    private static func strip(_ id: String, key: String) -> String? {
        let prefix = key + "/"
        return id.hasPrefix(prefix) ? String(id.dropFirst(prefix.count)) : nil
    }

    /// Section names that are safe as keys and unique: "Talks", "Talks 2"…
    public static func uniqueKeys(_ names: [String]) -> [String] {
        var used: Set<String> = []
        return names.map { name in
            let base = name.replacingOccurrences(of: "/", with: " ").trimmingCharacters(in: .whitespaces)
            let start = base.isEmpty ? "Playlist" : base
            var key = start
            var copy = 2
            while used.contains(key.lowercased()) {
                key = "\(start) \(copy)"
                copy += 1
            }
            used.insert(key.lowercased())
            return key
        }
    }
}

/// Where a playlist's listening stands, keyed by chapter id: what is listened, started, flagged,
/// reordered and removed. Combining and splitting playlists moves it along with the chapters.
public struct PlaylistProgress: Equatable, Sendable {
    public var finished: [String] = []
    public var positions: [String: Double] = [:]
    public var fractions: [String: Double] = [:]
    public var flagged: [String] = []
    public var order: [String] = []
    public var hidden: [String] = []

    public init(finished: [String] = [], positions: [String: Double] = [:], fractions: [String: Double] = [:],
                flagged: [String] = [], order: [String] = [], hidden: [String] = []) {
        self.finished = finished
        self.positions = positions
        self.fractions = fractions
        self.flagged = flagged
        self.order = order
        self.hidden = hidden
    }

    /// The same progress with every id changed by `transform`; ids it returns nil for are dropped.
    public func mapping(_ transform: (String) -> String?) -> PlaylistProgress {
        func dict(_ values: [String: Double]) -> [String: Double] {
            Dictionary(values.compactMap { key, value in transform(key).map { ($0, value) } },
                       uniquingKeysWith: { first, _ in first })
        }
        return PlaylistProgress(finished: finished.compactMap(transform), positions: dict(positions),
                                fractions: dict(fractions), flagged: flagged.compactMap(transform),
                                order: order.compactMap(transform), hidden: hidden.compactMap(transform))
    }

    public static func + (lhs: PlaylistProgress, rhs: PlaylistProgress) -> PlaylistProgress {
        PlaylistProgress(finished: lhs.finished + rhs.finished,
                         positions: lhs.positions.merging(rhs.positions) { first, _ in first },
                         fractions: lhs.fractions.merging(rhs.fractions) { first, _ in first },
                         flagged: lhs.flagged + rhs.flagged, order: lhs.order + rhs.order,
                         hidden: lhs.hidden + rhs.hidden)
    }

    public static func += (lhs: inout PlaylistProgress, rhs: PlaylistProgress) {
        lhs = lhs + rhs
    }
}

/// Combining playlists into one and splitting them again, as plain data, so it can be tested.
public enum PlaylistCombine {
    /// One playlist going into a combination.
    public struct Part: Sendable {
        /// Its current source keys ([""] for an ordinary one-folder playlist).
        public var keys: [String]
        /// A name per source for its section: the playlist's name for a one-folder playlist.
        public var names: [String]
        public var progress: PlaylistProgress
        /// Its chapters in play order, as last loaded, to keep that order in the combination.
        public var chapterIDs: [String]

        public init(keys: [String], names: [String], progress: PlaylistProgress, chapterIDs: [String]) {
            self.keys = keys
            self.names = names
            self.progress = progress
            self.chapterIDs = chapterIDs
        }
    }

    public struct Result: Equatable, Sendable {
        /// One key per source, in order: every source of the first part, then the next part's…
        public var keys: [String]
        public var progress: PlaylistProgress
    }

    /// Puts the parts one after the other, each source as a section, keeping all their progress.
    /// The play order is the first part's chapters, then the second's, and so on.
    public static func combine(_ parts: [Part]) -> Result {
        let newKeys = PlaylistSources.uniqueKeys(parts.flatMap(\.names))
        var keys: [String] = []
        var progress = PlaylistProgress()
        var order: [String] = []
        for part in parts {
            let mine = Array(newKeys[keys.count..<(keys.count + part.keys.count)])
            keys += mine
            let rename: (String) -> String? = { id in
                PlaylistSources.locate(id, keys: part.keys).map { PlaylistSources.chapterID(key: mine[$0.source], path: $0.path) }
            }
            var moved = part.progress.mapping(rename)
            moved.order = []
            progress += moved
            order += (part.progress.order.isEmpty ? part.chapterIDs : part.progress.order).compactMap(rename)
        }
        progress.order = order
        return Result(keys: keys, progress: progress)
    }

    /// The progress of one source on its own again, with its key taken off the ids.
    public static func split(_ progress: PlaylistProgress, keys: [String], source: Int) -> PlaylistProgress {
        progress.mapping { id in
            PlaylistSources.locate(id, keys: keys).flatMap { $0.source == source ? $0.path : nil }
        }
    }
}
