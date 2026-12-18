import Foundation
import PlayerCore
import SwiftData

// Names, orders and artwork the AI chose through the connector. Each is saved in the library only:
// files and folders never move or change name. Every one is acknowledged, applied or not (its
// playlist may be gone).

extension ConnectorSync {
    /// Saves new playlist and episode names. Returns how many changed.
    func applyRenames(_ renames: [ConnectorRename], to records: [PlaylistRecord], context: ModelContext) -> Int {
        var changed = 0
        for rename in renames {
            guard let record = records.first(where: { $0.connectorID == rename.playlistID }) else { continue }
            let name = rename.name.trimmingCharacters(in: .whitespacesAndNewlines)
            switch rename.kind {
            case .playlist:
                guard !name.isEmpty, record.name != name else { continue }
                record.name = String(name.prefix(120))
                changed += 1
            case .episode:
                guard let episodeID = rename.episodeID,
                      let chapterID = Connector.chapterID(fromEpisodeID: episodeID, playlistID: rename.playlistID)
                else { continue }
                let new: String? = name.isEmpty ? nil : String(name.prefix(120))
                guard record.episodeTitles[chapterID] != new else { continue }
                record.episodeTitles[chapterID] = new
                changed += 1
            }
        }
        if changed > 0 { try? context.save() }
        return changed
    }

    /// Applies library orders, playing orders and artwork. Returns how many changed.
    func applyEdits(_ edits: [ConnectorEdit], to records: [PlaylistRecord], context: ModelContext) -> Int {
        var changed = 0
        for edit in edits {
            let record = records.first { $0.connectorID == edit.playlistID }
            let applied = switch edit.kind {
            case .playlistOrder: Self.sortLibrary(edit.playlistIDs ?? [], context: context)
            case .episodeOrder: record.map { Self.order($0, episodeIDs: edit.episodeIDs ?? []) } ?? false
            case .artwork: record.map { Self.setArtwork(edit.artwork ?? "", on: $0) } ?? false
            case .unknown: false
            }
            if applied { changed += 1 }
        }
        if changed > 0 { try? context.save() }
        return changed
    }

    /// Every playlist in the library's order.
    static func library(_ context: ModelContext) -> [PlaylistRecord] {
        let newestFirst = FetchDescriptor<PlaylistRecord>(sortBy: [SortDescriptor(\.addedAt, order: .reverse)])
        return PlaylistRecord.libraryOrder((try? context.fetch(newestFirst)) ?? [])
    }

    private static func sortLibrary(_ wanted: [String], context: ModelContext) -> Bool {
        guard !wanted.isEmpty else { return false }
        let current = library(context)
        // A playlist that isn't shared has no connector ID: it keeps its place among the rest.
        let ids = current.enumerated().map { $1.connectorID.isEmpty ? "#\($0)" : $1.connectorID }
        for (index, id) in ConnectorEdit.reordered(ids, wanted: wanted).enumerated() {
            guard let found = ids.firstIndex(of: id) else { continue }
            if current[found].libraryPosition != index { current[found].libraryPosition = index }
        }
        return true
    }

    private static func order(_ record: PlaylistRecord, episodeIDs: [String]) -> Bool {
        let chapterIDs = episodeIDs.compactMap { Connector.chapterID(fromEpisodeID: $0, playlistID: record.connectorID) }
        guard !chapterIDs.isEmpty else { return false }
        let current = record.chapterIDs.isEmpty ? record.chapterOrder : record.chapterIDs
        record.chapterOrder = ConnectorEdit.reordered(current, wanted: chapterIDs)
        return true
    }

    private static func setArtwork(_ artwork: String, on record: PlaylistRecord) -> Bool {
        switch artwork {
        case "automatic": record.artwork = .automatic
        case "lectern": record.artwork = .lectern
        default:
            guard let preset = ArtworkPreset.all.first(where: { $0.id == artwork }) else { return false }
            record.artwork = .preset(preset)
        }
        return true
    }
}
