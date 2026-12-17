import Foundation
import PlayerCore

/// Listened chapters, resume points and review flags.
extension PlaylistRecord {
    func isListened(_ id: String) -> Bool { finishedChapterIDs.contains(id) }
    func isFlagged(_ id: String) -> Bool { flaggedChapterIDs.contains(id) }

    func status(of id: String) -> ChapterStatus {
        ChapterProgress.status(isListened: isListened(id), fraction: chapterFractions[id])
    }

    /// Listened chapters among the ones in the playlist now. Until it is opened once after an
    /// update (when `chapterIDs` is still empty), a plain count of the listened list.
    var listenedCount: Int {
        guard !chapterIDs.isEmpty else { return min(finishedChapterIDs.count, chapterCount) }
        return ChapterProgress.listenedCount(of: chapterIDs, listened: Set(finishedChapterIDs))
    }

    /// Where to start a chapter: its resume point, or the beginning.
    func resumePosition(of id: String) -> TimeInterval {
        isListened(id) ? 0 : chapterPositions[id] ?? 0
    }

    /// Notes where a chapter was left. Listened chapters start over next time, so they keep no point.
    func recordStop(chapterID id: String, position: TimeInterval, duration: TimeInterval) {
        if ChapterProgress.isListened(position: position, duration: duration) {
            markListened(id)
        } else if isListened(id) {
            clearResumePoint(id)
        } else if let point = ChapterProgress.resumePoint(position: position, duration: duration) {
            chapterPositions[id] = point
            if duration > 0 { chapterFractions[id] = point / duration }
        } else {
            clearResumePoint(id)
        }
    }

    /// Where the player is now: chapter, position and the current chapter's resume point.
    @MainActor
    func savePosition(of player: AudioPlayer) {
        currentChapterIndex = player.navigator.currentIndex
        positionSeconds = player.currentTime
        lastPlayedAt = .now
        chapterCount = player.chapters.count
        currentSectionTitle = player.currentChapter?.chapter.sectionTitle
        if let current = player.currentChapter {
            recordStop(chapterID: current.id, position: player.currentTime, duration: player.duration)
        }
    }

    func markListened(_ id: String) {
        if !isListened(id) { finishedChapterIDs.append(id) }
        clearResumePoint(id)
    }

    /// Unmarking starts the chapter over: its resume point goes too.
    func markUnlistened(_ id: String) {
        finishedChapterIDs.removeAll { $0 == id }
        clearResumePoint(id)
    }

    func setFlagged(_ flagged: Bool, _ id: String) {
        flaggedChapterIDs.removeAll { $0 == id }
        if flagged { flaggedChapterIDs.append(id) }
    }

    func markAllListened(_ ids: [String]) { ids.forEach(markListened) }

    /// A fresh pass: nothing listened, every chapter from its start, back to the first chapter.
    /// Review flags stay; they are cleared on their own.
    func markAllUnlistened() {
        finishedChapterIDs = []
        chapterPositions = [:]
        chapterFractions = [:]
        currentChapterIndex = 0
        positionSeconds = 0
    }

    private func clearResumePoint(_ id: String) {
        chapterPositions[id] = nil
        chapterFractions[id] = nil
    }
}

/// The playlist as it plays.
extension PlaylistRecord {
    /// The folders' chapters in this playlist's own order, without the ones removed in Edit.
    /// Also remembers their IDs, for the library card's count.
    func arrangedChapters(in folders: PlaylistFolders) throws -> [(chapter: Chapter, url: URL)] {
        let all = try folders.chapters()
        let urls = Dictionary(all.map { ($0.chapter.id, $0.url) }, uniquingKeysWith: { first, _ in first })
        let arranged = PlaylistArrangement.arranged(all.map(\.chapter), order: chapterOrder, hidden: hiddenChapters)
            .compactMap { chapter in urls[chapter.id].map { (chapter: chapter, url: $0) } }
        let ids = arranged.map(\.chapter.id)
        if chapterIDs != ids { chapterIDs = ids }
        if chapterCount != ids.count { chapterCount = ids.count }
        return arranged
    }
}
