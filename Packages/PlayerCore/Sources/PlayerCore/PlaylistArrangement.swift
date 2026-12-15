import Foundation

/// A playlist's own order and removed episodes, on top of the files in its folder.
public enum PlaylistArrangement {
    /// The chapters to play: `hidden` ones left out, those named in `order` first and in that
    /// order, then any others (files added to the folder later) in their natural order.
    /// Sections are dropped once a custom order mixes them, since they would no longer be runs.
    public static func arranged(_ chapters: [Chapter], order: [String], hidden: [String]) -> [Chapter] {
        let hiddenSet = Set(hidden)
        let visible = chapters.filter { !hiddenSet.contains($0.id) }
        guard !order.isEmpty else { return visible }
        let position = Dictionary(order.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        let ordered = visible
            .filter { position[$0.id] != nil }
            .sorted { (position[$0.id] ?? 0) < (position[$1.id] ?? 0) }
        let rest = visible.filter { position[$0.id] == nil }
        return ordered + rest
    }

    /// A file name that doesn't clash with `existing`: "Talk.mp3", then "Talk 2.mp3", "Talk 3.mp3"…
    public static func uniqueFileName(_ name: String, existing: Set<String>) -> String {
        guard existing.contains(name) else { return name }
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var copy = 2
        while true {
            let candidate = ext.isEmpty ? "\(base) \(copy)" : "\(base) \(copy).\(ext)"
            if !existing.contains(candidate) { return candidate }
            copy += 1
        }
    }
}
