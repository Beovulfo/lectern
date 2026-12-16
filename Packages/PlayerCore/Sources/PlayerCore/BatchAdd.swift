import Foundation

/// Adding several folders at once from the Files picker: one playlist per folder, or merged into one.
public enum BatchAdd {
    /// What happens to one picked folder or file.
    public enum Status: Equatable, Sendable {
        /// Becomes a playlist (or a section of the merged one), with this many episodes.
        case ready(episodes: Int)
        /// Already a playlist, or part of one: left as it is.
        case alreadyAdded
        /// No audio in it: nothing to add.
        case noAudio
        /// It could not be read.
        case unreadable
    }

    /// Names for the new playlists, in order: each one's own name, made unique among themselves and
    /// against the names already in the library ("Biology", "Biology 2"), ignoring case.
    /// The player tells playlists apart by name, so two must never share one.
    public static func uniqueNames(_ names: [String], existing: [String]) -> [String] {
        var used = Set(existing.map { $0.lowercased() })
        return names.map { name in
            let trimmed = name.trimmingCharacters(in: .whitespaces)
            let start = trimmed.isEmpty ? "Playlist" : trimmed
            var candidate = start
            var copy = 2
            while used.contains(candidate.lowercased()) {
                candidate = "\(start) \(copy)"
                copy += 1
            }
            used.insert(candidate.lowercased())
            return candidate
        }
    }

    /// The line over the confirm button: "6 playlists will be created",
    /// "1 playlist with 6 sections will be created", or "Nothing new to add".
    public static func summary(adding count: Int, merged: Bool) -> String {
        switch count {
        case 0: return "Nothing new to add"
        case 1: return "1 playlist will be created"
        default: return merged ? "1 playlist with \(count) sections will be created" : "\(count) playlists will be created"
        }
    }

    /// The confirm button's title.
    public static func actionTitle(adding count: Int, merged: Bool) -> String {
        count <= 1 || merged ? "Add Playlist" : "Add \(count) Playlists"
    }

    /// A name for the merged playlist: the folder the picked items share, else the first one's name.
    /// Picking "Biology" and "Physics" inside "Year 2" suggests "Year 2".
    public static func suggestedMergeName(parents: [String], names: [String]) -> String {
        let distinct = Set(parents)
        if distinct.count == 1, let parent = parents.first, !isGenericFolder(parent) { return parent }
        return names.first ?? "Playlist"
    }

    /// Top-level folders whose name says nothing about the playlist.
    private static func isGenericFolder(_ name: String) -> Bool {
        let generic = ["", "/", "Documents", "Downloads", "iCloud Drive", "Mobile Documents", "On My iPhone",
                       "com~apple~CloudDocs", "Imported", "Inbox", "tmp"]
        return generic.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
    }
}
