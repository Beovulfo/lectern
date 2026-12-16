import Foundation
import Observation
import PlayerCore
import UIKit

/// Downloads picked episodes into a playlist folder, one at a time, with each one's progress.
/// A transcript the feed offers is saved next to the audio as "Episode.vtt" (or .srt), its chapters
/// as "Episode.chapters.vtt" (topic anchors), and the
/// show's artwork as the folder's cover. Nothing runs in the background after Lectern is closed.
@MainActor
@Observable
final class PodcastDownloader {
    enum Status: Equatable {
        case waiting
        case downloading(Double)
        case done
        case failed(String)
    }

    private(set) var status: [PodcastEpisode.ID: Status] = [:]
    private(set) var isRunning = false

    /// Episodes saved or already in the folder, for "3 of 5".
    var doneCount: Int { status.values.filter { $0 == .done }.count }
    var failedCount: Int { status.values.filter { if case .failed = $0 { true } else { false } }.count }

    /// Downloads the episodes, oldest first, into `folder` (already opened for access by the caller).
    func download(_ episodes: [PodcastEpisode], of feed: PodcastFeed, into folder: URL) async {
        isRunning = true
        let ordered = episodes.sorted { ($0.published ?? .distantPast) < ($1.published ?? .distantPast) }
        status = Dictionary(ordered.map { ($0.id, Status.waiting) }, uniquingKeysWith: { first, _ in first })
        // Keep the screen on and ask iOS for a little time if Lectern goes to the background.
        UIApplication.shared.isIdleTimerDisabled = true
        let backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Podcast download")
        defer {
            UIApplication.shared.isIdleTimerDisabled = false
            UIApplication.shared.endBackgroundTask(backgroundTask)
            isRunning = false
        }
        await saveCover(of: feed, in: folder)
        defer { if doneCount > 0 { Self.remember(feed, in: folder) } }
        for episode in ordered {
            guard !Task.isCancelled else {
                status[episode.id] = nil
                continue
            }
            do {
                try await save(episode, in: folder)
                status[episode.id] = .done
            } catch is CancellationError {
                status[episode.id] = nil
            } catch {
                status[episode.id] = .failed(error.localizedDescription)
            }
        }
    }

    private func save(_ episode: PodcastEpisode, in folder: URL) async throws {
        let target = folder.appending(path: episode.audioFileName)
        if !FileManager.default.fileExists(atPath: target.path) {
            status[episode.id] = .downloading(0)
            let id = episode.id
            let temporary = try await Self.downloadFile(episode.audioURL) { [weak self] fraction in
                Task { @MainActor in
                    if case .downloading = self?.status[id] { self?.status[id] = .downloading(fraction) }
                }
            }
            try Self.move(temporary, to: target)
        }
        // The transcript is a bonus: the episode counts as saved without it.
        if let link = episode.transcript, let name = episode.transcriptFileName {
            let sidecar = folder.appending(path: name)
            if !FileManager.default.fileExists(atPath: sidecar.path),
               let text = try? await PodcastClient.data(from: link.url), !text.isEmpty {
                try? Self.write(text, to: sidecar)
            }
        }
        // So are the topics, saved as "Episode.chapters.vtt" so they work like any other topic file.
        if let link = episode.chaptersURL, let name = episode.chaptersFileName {
            let sidecar = folder.appending(path: name)
            if !FileManager.default.fileExists(atPath: sidecar.path),
               let json = try? await PodcastClient.data(from: link) {
                let topics = TopicFile.parseJSONChapters(json)
                if !topics.isEmpty {
                    try? Self.write(Data(TopicFile.webVTT(topics, duration: episode.duration).utf8), to: sidecar)
                }
            }
        }
    }

    /// The show's artwork as cover.jpg (or .png), shown on the lock screen, unless the folder has a cover.
    private func saveCover(of feed: PodcastFeed, in folder: URL) async {
        guard let artwork = feed.artworkURL else { return }
        let existing = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        let covers: Set = ["cover.jpg", "cover.jpeg", "cover.png", "folder.jpg", "folder.jpeg", "folder.png"]
        guard !existing.contains(where: { covers.contains($0.lowercased()) }),
              let image = try? await PodcastClient.data(from: artwork), !image.isEmpty
        else { return }
        let isPNG = image.starts(with: [0x89, 0x50, 0x4E, 0x47])
        try? Self.write(image, to: folder.appending(path: isPNG ? "cover.png" : "cover.jpg"))
    }

    // MARK: - Files

    /// The show info in a folder of downloaded episodes, if Lectern downloaded any there.
    nonisolated static func showInfo(in folder: URL) -> PodcastShowInfo? {
        (try? Data(contentsOf: folder.appending(path: PodcastShowInfo.fileName))).flatMap(PodcastShowInfo.decode)
    }

    /// Saves the feed and newest episode next to the downloads, for "Check for new episodes".
    private static func remember(_ feed: PodcastFeed, in folder: URL) {
        guard let feedURL = feed.feedURL else { return }
        let info = (showInfo(in: folder) ?? PodcastShowInfo(title: feed.title, feedURL: feedURL, newestSeen: nil))
            .updated(with: feed)
        if let data = try? info.encoded() { try? write(data, to: folder.appending(path: PodcastShowInfo.fileName)) }
    }

    /// Downloads to a temporary file, reporting progress from 0 to 1. Stops when the task is cancelled.
    private nonisolated static func downloadFile(
        _ url: URL, progress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        do {
            return try await downloadOnce(PodcastLink.secure(url), progress: progress)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            // Some podcast hosts still only serve plain http.
            guard url.scheme?.lowercased() == "http" else { throw error }
            return try await downloadOnce(url, progress: progress)
        }
    }

    private nonisolated static func downloadOnce(
        _ url: URL, progress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        let handle = DownloadHandle()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<URL, Error>) in
                let task = URLSession.shared.downloadTask(with: PodcastClient.request(url)) { file, response, error in
                    handle.finish()
                    if let error {
                        let cancelled = (error as? URLError)?.code == .cancelled
                        continuation.resume(throwing: cancelled ? CancellationError() : error)
                        return
                    }
                    if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                        continuation.resume(throwing: PodcastClient.ClientError.server(status: http.statusCode))
                        return
                    }
                    guard let file else {
                        continuation.resume(throwing: URLError(.cannotCreateFile))
                        return
                    }
                    // The system deletes `file` when this handler returns: move it somewhere of ours first.
                    let kept = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
                    do {
                        try FileManager.default.moveItem(at: file, to: kept)
                        continuation.resume(returning: kept)
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
                handle.start(task, progress: progress)
            }
        } onCancel: {
            handle.cancel()
        }
    }

    /// Moves a finished download into the playlist folder, which can be in iCloud Drive.
    private nonisolated static func move(_ file: URL, to target: URL) throws {
        var coordinationError: NSError?
        var moveError: Error?
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forReplacing,
                                       error: &coordinationError) { writeURL in
            do {
                try FileManager.default.moveItem(at: file, to: writeURL)
            } catch {
                moveError = error
            }
        }
        if let error = coordinationError ?? moveError {
            try? FileManager.default.removeItem(at: file)
            throw error
        }
    }

    private nonisolated static func write(_ data: Data, to target: URL) throws {
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forReplacing,
                                       error: &coordinationError) { writeURL in
            do {
                try data.write(to: writeURL, options: .atomic)
            } catch {
                writeError = error
            }
        }
        if let error = coordinationError ?? writeError { throw error }
    }
}

/// Holds a running download task and its progress observation, so cancelling the Swift task stops it.
private final class DownloadHandle: @unchecked Sendable {
    private let lock = NSLock()
    private var task: URLSessionDownloadTask?
    private var observation: NSKeyValueObservation?
    private var isCancelled = false
    private var lastPercent = -1

    func start(_ task: URLSessionDownloadTask, progress: @escaping @Sendable (Double) -> Void) {
        let observation = task.progress.observe(\.fractionCompleted) { [weak self] value, _ in
            guard let self else { return }
            let fraction = value.fractionCompleted
            // Report each whole percent once, not every few kilobytes.
            let percent = Int(fraction * 100)
            let isNew = lock.withLock {
                guard percent != lastPercent else { return false }
                lastPercent = percent
                return true
            }
            if isNew { progress(fraction) }
        }
        let cancelled = lock.withLock {
            self.task = task
            self.observation = observation
            return isCancelled
        }
        if cancelled { task.cancel() } else { task.resume() }
    }

    func cancel() {
        let task = lock.withLock {
            isCancelled = true
            return self.task
        }
        task?.cancel()
    }

    func finish() {
        lock.withLock {
            observation?.invalidate()
            observation = nil
        }
    }
}
