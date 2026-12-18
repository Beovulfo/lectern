import AVFoundation
import Foundation
import Observation
import PlayerCore
import SwiftData

/// Keeps the AI connector in step with Lectern. There is nothing running in the background:
/// it uploads the shared playlists and picks up topics the AI saved when Lectern comes to the
/// front, when a playlist is shared, and on "Sync now".
@MainActor
@Observable
final class ConnectorSync {
    enum Phase: Equatable {
        case off
        case idle
        case working(String)
    }

    private(set) var credentials: ConnectorCredentials?
    private(set) var phase: Phase = .off
    private(set) var pairingCode: ConnectorPairingCode?
    private(set) var pairingCodeExpiry: Date?
    private(set) var usedBytes = 0
    private(set) var quotaBytes = 5 * 1024 * 1024
    private(set) var lastSynced: Date?
    /// Plain words for the last thing that went wrong, shown on the AI connector screen.
    var errorMessage: String?
    /// Playlists just shared whose episodes have no transcript yet: Lectern offers to transcribe them.
    struct MissingTranscripts {
        let items: [ConnectorMissingEpisodes]
        var episodeCount: Int { items.reduce(0) { $0 + $1.episodes.count } }
    }
    var missingTranscripts: MissingTranscripts?
    /// Something the person should know after a sync, such as topics kept because they changed them.
    var notice: String?

    /// The HTTP status of the last refusal: 413 means this account's space is full.
    @ObservationIgnored private var lastRefusal: Int?
    @ObservationIgnored private var versions: ConnectorVersionBook
    @ObservationIgnored private let defaults = UserDefaults.standard
    private static let versionsKey = "connectorVersions"
    private static let lastSyncedKey = "connectorLastSynced"

    init() {
        let stored = UserDefaults.standard.data(forKey: Self.versionsKey)
        versions = stored.flatMap { try? JSONDecoder().decode(ConnectorVersionBook.self, from: $0) } ?? ConnectorVersionBook()
        credentials = ConnectorKeychain.load()
        lastSynced = UserDefaults.standard.object(forKey: Self.lastSyncedKey) as? Date
        phase = credentials == nil ? .off : .idle
    }

    var isOn: Bool { credentials != nil }
    var isWorking: Bool { if case .working = phase { true } else { false } }
    var mcpURL: URL { client.mcpURL }

    private var client: ConnectorClient {
        ConnectorClient(baseURL: Features.connectorBaseURL, credentials: credentials)
    }

    // MARK: Turning it on and off

    /// "Turn on": an account with no name or email, a code to type in Claude or ChatGPT, and the
    /// playlists to share (all of them by default), most recently played first.
    func turnOn(sharing playlists: [PlaylistRecord], context: ModelContext) async {
        guard !isOn else { return }
        await run("Turning on…") {
            let created = try await client.createAccount()
            ConnectorKeychain.save(created)
            credentials = created
            try await refreshPairingCode()
        }
        guard isOn else { return }
        await share(playlists, context: context)
    }

    func refreshPairingCode() async throws {
        let code = try await client.pairingCode()
        pairingCode = code
        pairingCodeExpiry = .now.addingTimeInterval(TimeInterval(code.expiresIn))
    }

    func newPairingCode() async {
        await run("Making a code…") { try await refreshPairingCode() }
    }

    /// "Turn off and delete": everything on the server goes, and the AI loses access.
    func turnOffAndDelete(context: ModelContext) async {
        await run("Deleting…") {
            try? await client.deleteAccount()
            for record in sharedPlaylists(context) { record.sharedWithAI = false }
            try? context.save()
            ConnectorKeychain.delete()
            credentials = nil
            versions = ConnectorVersionBook()
            saveVersions()
            pairingCode = nil
            usedBytes = 0
            lastSynced = nil
            defaults.removeObject(forKey: Self.lastSyncedKey)
        }
        phase = .off
    }

    // MARK: Syncing

    /// Uploads every shared playlist, then saves the topics the AI made. Runs when Lectern opens.
    func syncAll(context: ModelContext, player: AudioPlayer?) async {
        guard isOn, !isWorking else { return }
        await run("Syncing…") {
            for record in sharedPlaylists(context) {
                _ = try await upload(record)
            }
            try await applyChanges(context: context, player: player)
            try await refreshStatus()
            lastSynced = .now
            defaults.set(lastSynced, forKey: Self.lastSyncedKey)
        }
    }

    /// Topics Claude or ChatGPT saved: written as the episode's topic file, like topics made by hand.
    /// Names it gave: kept in the library, shown instead of the file's or folder's name.
    private func applyChanges(context: ModelContext, player: AudioPlayer?) async throws {
        let (changes, renames, edits) = try await client.changes()
        guard !changes.isEmpty || !renames.isEmpty || !edits.isEmpty else { return }
        let records = sharedPlaylists(context)
        let renamed = applyRenames(renames, to: records, context: context)
            + applyEdits(edits, to: records, context: context)
        var done: [ConnectorChange] = []
        var kept: [String] = []
        var saved = 0
        for change in changes {
            guard let record = records.first(where: { $0.connectorID == change.playlistID }),
                  let chapterID = Connector.chapterID(fromEpisodeID: change.episodeID, playlistID: change.playlistID),
                  let folders = try? record.openFolders() else {
                done.append(change) // its playlist isn't shared any more: nothing to save it to
                continue
            }
            defer { folders.stopAccessing() }
            guard let url = folders.url(ofChapterID: chapterID) else {
                done.append(change)
                continue
            }
            let current = TopicFiles.topics(for: url)
            switch versions.decision(for: change, currentTopics: current) {
            case .apply:
                let duration = await Self.duration(of: url)
                try TopicFiles.save(change.markers, for: url, duration: duration)
                versions.applied(change)
                player?.showTopics(change.markers, for: url)
                saved += 1
                done.append(change)
            case .alreadyApplied:
                done.append(change)
            case .keepLocal:
                kept.append(Chapter(relativePath: chapterID).displayTitle)
                done.append(change)
            }
        }
        saveVersions()
        try await client.acknowledge(done, renamed: renames, edited: edits)
        if !kept.isEmpty {
            notice = "Kept your own chapters for “\(kept.joined(separator: "”, “"))”: "
                + "you changed them on this iPhone after the AI read them."
        } else if saved > 0 {
            notice = saved == 1 ? "Your AI added chapters to 1 episode." : "Your AI added chapters to \(saved) episodes."
        } else if renamed > 0 {
            notice = renamed == 1 ? "Your AI tidied up 1 thing." : "Your AI tidied up \(renamed) things."
        }
    }

    func refreshStatus() async throws {
        let status = try await client.status()
        usedBytes = status.usedBytes
        quotaBytes = status.quotaBytes
    }

    // MARK: Building an upload

    /// Uploads one playlist. Returns its episodes that have no transcript yet.
    private func upload(_ record: PlaylistRecord) async throws -> [(url: URL, duration: TimeInterval)] {
        let folders = try record.openFolders()
        defer { folders.stopAccessing() }
        let hidden = Set(record.hiddenChapters)
        let items = try folders.chapters().filter { !hidden.contains($0.chapter.id) }
        let answers = QuizSession.savedAnswers(from: defaults.data(forKey: QuizSession.answersStorageKey))
        var episodes: [ConnectorEpisodeUpload] = []
        var missing: [(url: URL, duration: TimeInterval)] = []
        for item in items.prefix(Connector.maxEpisodesPerPlaylist) {
            let cues = TranscriptFiles.cues(for: item.url)
            guard let duration = await Self.duration(of: item.url) ?? cues.last?.end else { continue }
            if cues.isEmpty { missing.append((item.url, duration)) }
            let topics = TopicFiles.topics(for: item.url)
            let id = Connector.episodeID(playlistID: record.connectorID, chapterID: item.chapter.id)
            episodes.append(ConnectorEpisodeUpload(
                playlistID: record.connectorID, chapter: item.chapter, chapterID: item.chapter.id,
                duration: duration, topics: topics, version: versions.version(for: id, topics: topics),
                cues: cues, notes: notes(for: item.chapter.id, in: folders),
                answers: answers.filter { $0.chapterID == item.chapter.id }, playlist: record.name))
        }
        saveVersions()
        let position = record.modelContext.flatMap { Self.library($0).firstIndex(of: record) }
        let playlist = ConnectorPlaylistUpload(name: record.name, episodes: episodes, position: position,
                                               artwork: record.connectorArtwork)
        let result = try await client.share(playlist, id: record.connectorID)
        usedBytes = result.usedBytes
        quotaBytes = result.quotaBytes
        return missing
    }

    /// The episode's notes file ("Episode.notes.md"), as entries; only their text is sent.
    private func notes(for chapterID: String, in folders: PlaylistFolders) -> [VoiceNoteEntry] {
        guard let location = folders.location(ofChapterID: chapterID) else { return [] }
        let url = location.folder.appending(path: NotesDocument.path(forChapterPath: location.path))
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return NotesDocument.parse(text)
    }

    private static func duration(of url: URL) async -> TimeInterval? {
        guard let length = try? await AVURLAsset(url: url).load(.duration), length.isNumeric else { return nil }
        let seconds = length.seconds
        return seconds > 0 ? seconds : nil
    }

    private func sharedPlaylists(_ context: ModelContext) -> [PlaylistRecord] {
        let all = (try? context.fetch(FetchDescriptor<PlaylistRecord>())) ?? []
        return all.filter { $0.sharedWithAI && !$0.connectorID.isEmpty }
    }

    private func saveVersions() {
        defaults.set(try? JSONEncoder().encode(versions), forKey: Self.versionsKey)
    }

    /// Runs one step, showing what it's doing, and turns a failure into words on the screen.
    private func run(_ label: String, _ work: () async throws -> Void) async {
        phase = .working(label)
        errorMessage = nil
        lastRefusal = nil
        do {
            try await work()
        } catch let refusal as ConnectorRefusal {
            lastRefusal = refusal.status
            errorMessage = refusal.message
        } catch let error as URLError where error.code == .notConnectedToInternet || error.code == .networkConnectionLost {
            errorMessage = "You're offline. Lectern tries again next time it opens."
        } catch {
            errorMessage = error.localizedDescription
        }
        phase = isOn ? .idle : .off
    }
}

// MARK: - Sharing playlists

extension ConnectorSync {
    /// Shares playlists, most recently played first, until the space runs out; says which didn't fit.
    /// Episodes still without a transcript are offered for transcribing (`missingTranscripts`).
    func share(_ records: [PlaylistRecord], context: ModelContext) async {
        let ordered = records.sorted { ($0.lastPlayedAt ?? $0.addedAt) > ($1.lastPlayedAt ?? $1.addedAt) }
        var missing: [ConnectorMissingEpisodes] = []
        var full: [String] = []
        var failure: String?
        for record in ordered {
            if record.connectorID.isEmpty { record.connectorID = Connector.newPlaylistID() }
            var episodes: [(url: URL, duration: TimeInterval)] = []
            await run("Sharing “\(record.name)”…") { episodes = try await upload(record) }
            if let message = errorMessage {
                if lastRefusal == 413 { full.append(record.name) } else { failure = message }
                record.sharedWithAI = false
            } else {
                record.sharedWithAI = true
                if !episodes.isEmpty { missing.append(.init(playlist: record, episodes: episodes)) }
            }
        }
        try? context.save()
        errorMessage = failure
        if !full.isEmpty {
            notice = "No room for “\(full.joined(separator: "”, “"))”: each person gets "
                + "\(Self.megabytes(quotaBytes)) of text. Stop sharing a playlist you don't need to make room."
        }
        if !missing.isEmpty { missingTranscripts = MissingTranscripts(items: missing) }
    }

    func share(_ record: PlaylistRecord, context: ModelContext) async {
        await share([record], context: context)
    }

    static func megabytes(_ bytes: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }

    /// "Share with AI" off: the AI can't see it any more, and the server's copy is deleted.
    func unshare(_ record: PlaylistRecord, context: ModelContext) async {
        record.sharedWithAI = false
        try? context.save()
        guard !record.connectorID.isEmpty else { return }
        await run("Stopping…") {
            try await client.unshare(playlistID: record.connectorID)
            versions.forget(playlistID: record.connectorID)
            saveVersions()
            try await refreshStatus()
        }
    }

    /// Transcribes the shared playlists' episodes that have no transcript, one at a time, then uploads again.
    func transcribeMissing(_ request: MissingTranscripts, transcriber: EpisodeTranscriber) async {
        var done = 0
        for item in request.items {
            await transcribeMissing(item.episodes, of: item.playlist, transcriber: transcriber,
                                    counting: (done, request.episodeCount))
            done += item.episodes.count
        }
    }

    private func transcribeMissing(_ missing: [(url: URL, duration: TimeInterval)], of record: PlaylistRecord,
                                   transcriber: EpisodeTranscriber, counting: (done: Int, total: Int)) async {
        var failed: [String] = []
        var reason: String?
        // The episodes are inside the playlist's folders: keep them open while transcribing, or only
        // the playlist the player has open could be read.
        let folders = try? record.openFolders()
        defer { folders?.stopAccessing() }
        for (index, episode) in missing.enumerated() {
            phase = .working("Transcribing \(counting.done + index + 1) of \(counting.total)…")
            await FolderAccess.download(episode.url)
            // Wait for any episode already being transcribed (the one playing), or this one is skipped.
            while transcriber.working != nil {
                try? await Task.sleep(for: .seconds(1))
            }
            transcriber.errorMessage = nil
            transcriber.transcribe(episode.url, duration: episode.duration, language: TranscriptLanguageSetting.current)
            while transcriber.working != nil {
                try? await Task.sleep(for: .seconds(1))
            }
            // One episode without speech (music, silence) mustn't stop the others.
            if let error = transcriber.errorMessage {
                failed.append(episode.url.deletingPathExtension().lastPathComponent)
                reason = error
            }
        }
        // Named here, in the Share with AI sheet, not as an alert in the player later.
        transcriber.errorMessage = nil
        if let reason {
            notice = "Couldn't transcribe “\(failed.joined(separator: "”, “"))”: \(reason) "
                + "To try again, open the episode and tap Transcribe Now."
        }
        await run("Sharing “\(record.name)”…") { _ = try await upload(record) }
    }
}

/// A shared playlist's episodes that have no transcript yet.
struct ConnectorMissingEpisodes {
    let playlist: PlaylistRecord
    let episodes: [(url: URL, duration: TimeInterval)]
}

// MARK: - Names the AI gave

extension ConnectorSync {
    /// Saves new playlist and episode names in the library. Files and folders keep their names.
    /// Returns how many changed; every rename is acknowledged, applied or not (its playlist may be gone).
    fileprivate func applyRenames(_ renames: [ConnectorRename], to records: [PlaylistRecord],
                                  context: ModelContext) -> Int {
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

    /// Every playlist in the library's order.
    fileprivate static func library(_ context: ModelContext) -> [PlaylistRecord] {
        let newestFirst = FetchDescriptor<PlaylistRecord>(sortBy: [SortDescriptor(\.addedAt, order: .reverse)])
        return PlaylistRecord.libraryOrder((try? context.fetch(newestFirst)) ?? [])
    }

    /// Applies a library order, playing order or artwork. Returns how many changed.
    fileprivate func applyEdits(_ edits: [ConnectorEdit], to records: [PlaylistRecord], context: ModelContext) -> Int {
        var changed = 0
        for edit in edits {
            switch edit.kind {
            case .playlistOrder:
                guard let wanted = edit.playlistIDs else { continue }
                let current = Self.library(context)
                // A playlist that isn't shared has no connector ID: it keeps its place among the rest.
                let ids = current.enumerated().map { $1.connectorID.isEmpty ? "#\($0)" : $1.connectorID }
                let order = ConnectorEdit.reordered(ids, wanted: wanted)
                for (index, id) in order.enumerated() {
                    guard let at = ids.firstIndex(of: id) else { continue }
                    if current[at].libraryPosition != index { current[at].libraryPosition = index }
                }
                changed += 1
            case .episodeOrder:
                guard let playlistID = edit.playlistID, let wanted = edit.episodeIDs,
                      let record = records.first(where: { $0.connectorID == playlistID }) else { continue }
                let chapterIDs = wanted.compactMap { Connector.chapterID(fromEpisodeID: $0, playlistID: playlistID) }
                let current = record.chapterIDs.isEmpty ? record.chapterOrder : record.chapterIDs
                record.chapterOrder = ConnectorEdit.reordered(current, wanted: chapterIDs)
                changed += 1
            case .artwork:
                guard let playlistID = edit.playlistID, let artwork = edit.artwork,
                      let record = records.first(where: { $0.connectorID == playlistID }) else { continue }
                switch artwork {
                case "automatic": record.artwork = .automatic
                case "lectern": record.artwork = .lectern
                default:
                    guard let preset = ArtworkPreset.all.first(where: { $0.id == artwork }) else { continue }
                    record.artwork = .preset(preset)
                }
                changed += 1
            case .unknown:
                continue
            }
        }
        if changed > 0 { try? context.save() }
        return changed
    }
}
