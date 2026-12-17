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
    private(set) var quotaBytes = 1024 * 1024
    private(set) var lastSynced: Date?
    /// Plain words for the last thing that went wrong, shown on the AI connector screen.
    var errorMessage: String?
    /// A playlist just shared whose episodes have no transcript yet: Lectern offers to transcribe them.
    struct MissingTranscripts {
        let playlist: PlaylistRecord
        let episodes: [(url: URL, duration: TimeInterval)]
    }
    var missingTranscripts: MissingTranscripts?
    /// Something the person should know after a sync, such as topics kept because they changed them.
    var notice: String?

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

    /// "Turn on": an account with no name or email, then a code to type in Claude or ChatGPT.
    func turnOn() async {
        guard !isOn else { return }
        await run("Turning on…") {
            let created = try await client.createAccount()
            ConnectorKeychain.save(created)
            credentials = created
            try await refreshPairingCode()
        }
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

    // MARK: Sharing a playlist

    /// "Share with AI" on: uploads the playlist now. Episodes still without a transcript are offered
    /// for transcribing (`missingTranscripts`).
    func share(_ record: PlaylistRecord, context: ModelContext) async {
        if record.connectorID.isEmpty { record.connectorID = Connector.newPlaylistID() }
        record.sharedWithAI = true
        try? context.save()
        var missing: [(url: URL, duration: TimeInterval)] = []
        await run("Sharing “\(record.name)”…") {
            missing = try await upload(record)
        }
        if errorMessage != nil {
            // Not shared after all: the switch shows what is true.
            record.sharedWithAI = false
            try? context.save()
        } else if !missing.isEmpty {
            missingTranscripts = MissingTranscripts(playlist: record, episodes: missing)
        }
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

    /// Transcribes the shared playlist's episodes that have no transcript, one at a time, then uploads again.
    func transcribeMissing(_ missing: [(url: URL, duration: TimeInterval)], of record: PlaylistRecord,
                           transcriber: EpisodeTranscriber) async {
        var failed: String?
        for (index, episode) in missing.enumerated() {
            phase = .working("Transcribing \(index + 1) of \(missing.count)…")
            transcriber.errorMessage = nil
            transcriber.transcribe(episode.url, duration: episode.duration, language: TranscriptLanguageSetting.current)
            while transcriber.working != nil {
                try? await Task.sleep(for: .seconds(1))
            }
            // One episode without speech (music, silence) mustn't stop the others.
            failed = transcriber.errorMessage ?? failed
        }
        transcriber.errorMessage = failed
        await run("Sharing “\(record.name)”…") { _ = try await upload(record) }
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
    private func applyChanges(context: ModelContext, player: AudioPlayer?) async throws {
        let changes = try await client.changes()
        guard !changes.isEmpty else { return }
        let records = sharedPlaylists(context)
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
        try await client.acknowledge(done)
        if !kept.isEmpty {
            notice = "Kept your own topics for “\(kept.joined(separator: "”, “"))”: "
                + "you changed them on this iPhone after the AI read them."
        } else if saved > 0 {
            notice = saved == 1 ? "Your AI added topics to 1 episode." : "Your AI added topics to \(saved) episodes."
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
                answers: answers.filter { $0.chapterID == item.chapter.id }))
        }
        saveVersions()
        let playlist = ConnectorPlaylistUpload(name: record.name, episodes: episodes)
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
        do {
            try await work()
        } catch let refusal as ConnectorRefusal {
            errorMessage = refusal.message
        } catch let error as URLError where error.code == .notConnectedToInternet || error.code == .networkConnectionLost {
            errorMessage = "You're offline. Lectern tries again next time it opens."
        } catch {
            errorMessage = error.localizedDescription
        }
        phase = isOn ? .idle : .off
    }
}
