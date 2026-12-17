import AVFoundation
import PlayerCore

extension AudioPlayer {
    struct LoadedChapter: Identifiable {
        let chapter: Chapter
        let url: URL
        var id: String { chapter.id }
    }

    /// Where a chapter was when playback moved away from it, for its resume point and ring.
    struct ChapterStop {
        let playlist: String
        let chapterID: String
        let position: TimeInterval
        let duration: TimeInterval
    }

    var currentChapter: LoadedChapter? {
        chapters.indices.contains(navigator.currentIndex) ? chapters[navigator.currentIndex] : nil
    }

    /// Time until the sleep timer pauses playback, for display; nil when no timer is set.
    var sleepTimeLeft: TimeInterval? {
        switch sleepTimer {
        case .none: nil
        case .minutes: sleepRemaining
        case .endOfChapter: max(duration - currentTime, 0)
        }
    }

    /// Pauses for a call, Siri or another app, and resumes afterwards when iOS says it may.
    func handleInterruption(_ type: AVAudioSession.InterruptionType?, options: AVAudioSession.InterruptionOptions) {
        switch type {
        case .began:
            resumeAfterInterruption = isPlaying
            pause()
        case .ended:
            if resumeAfterInterruption, options.contains(.shouldResume) { play() }
            resumeAfterInterruption = false
        default:
            break
        }
    }

    /// After a chapter is marked unlistened, starts it over if it is the one loaded.
    /// Back before 95%, playing on to it counts as listening again.
    func restartIfCurrent(_ id: String) {
        guard currentChapter?.id == id else { return }
        seek(to: 0)
    }

    /// Reads the chapter markers stored inside an audio file, if any.
    static func embeddedMarkers(in asset: AVAsset) async -> [EpisodeMarker] {
        let languages = Locale.preferredLanguages
        guard let groups = try? await asset.loadChapterMetadataGroups(bestMatchingPreferredLanguages: languages)
        else { return [] }
        var raw: [EpisodeMarker] = []
        for group in groups {
            let titleItem = AVMetadataItem.metadataItems(
                from: group.items, filteredByIdentifier: .commonIdentifierTitle
            ).first
            let title = try? await titleItem?.load(.stringValue)
            raw.append(EpisodeMarker(title: (title ?? nil) ?? "", start: group.timeRange.start.seconds))
        }
        return EpisodeMarkers.cleaned(raw)
    }
}

extension Notification.Name {
    /// Posted by `AudioPlayer` when a chapter plays to 95% of its length; see `ChapterListenedKey`.
    static let chapterListened = Notification.Name("LecternChapterListened")
}

/// The `userInfo` keys of `chapterListened`: both values are strings.
enum ChapterListenedKey {
    static let playlist = "playlist"
    static let chapterID = "chapterID"
}

extension AudioPlayer {
    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func skip(_ interval: SkipInterval) {
        seek(to: interval.target(from: currentTime, duration: duration))
    }
}
