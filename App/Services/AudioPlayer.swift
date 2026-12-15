import AVFoundation
import Observation
import PlayerCore

/// Plays a playlist's chapters in order. The single source of playback state for the UI and lock screen.
@MainActor
@Observable
final class AudioPlayer {
    struct LoadedChapter: Identifiable {
        let chapter: Chapter
        let url: URL
        var id: String { chapter.id }
    }

    private(set) var playlistName = ""
    private(set) var chapters: [LoadedChapter] = []
    private(set) var navigator = PlaylistNavigator(count: 0)
    private(set) var isPlaying = false
    private(set) var currentTime: TimeInterval = 0
    /// Goes up on every seek, so the lock screen can follow jumps without watching the time.
    private(set) var seekCount = 0
    private(set) var duration: TimeInterval = 0
    /// Chapters embedded in the current file (common in .m4b audiobooks); empty when it has none.
    private(set) var markers: [EpisodeMarker] = []
    /// Playback speed, remembered between launches.
    var rate: Float = UserDefaults.standard.object(forKey: "playbackRate") as? Float ?? 1.0 {
        didSet {
            if isPlaying { player.rate = rate }
            UserDefaults.standard.set(rate, forKey: "playbackRate")
        }
    }

    /// The sleep timer that is set, and the listening time left on it (minutes timers only).
    private(set) var sleepTimer: SleepTimer?
    private(set) var sleepRemaining: TimeInterval = 0
    @ObservationIgnored private var lastTick: Date?

    /// Time until the sleep timer pauses playback, for display; nil when no timer is set.
    var sleepTimeLeft: TimeInterval? {
        switch sleepTimer {
        case .none: nil
        case .minutes: sleepRemaining
        case .endOfChapter: max(duration - currentTime, 0)
        }
    }

    /// Called when a chapter plays to its end, with that chapter's ID.
    var onChapterFinished: ((String) -> Void)?

    var currentChapter: LoadedChapter? {
        chapters.indices.contains(navigator.currentIndex) ? chapters[navigator.currentIndex] : nil
    }

    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var endObserver: NSObjectProtocol?
    @ObservationIgnored private var interruptionObserver: NSObjectProtocol?
    @ObservationIgnored private var routeObserver: NSObjectProtocol?
    /// When playback was last paused, to step back a little on resume.
    @ObservationIgnored private var pausedAt: Date?
    /// Whether audio was playing when a call or another app interrupted it.
    @ObservationIgnored private var resumeAfterInterruption = false
    /// The open playlist folder; security-scoped access stays on while it is loaded.
    @ObservationIgnored private(set) var folderURL: URL?

    init() {
        Self.configurePlaybackSession()
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            MainActor.assumeIsolated { self?.updateTime(time) }
        }
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
                .flatMap(AVAudioSession.InterruptionType.init(rawValue:))
            let options = AVAudioSession.InterruptionOptions(
                rawValue: note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            )
            MainActor.assumeIsolated { self?.handleInterruption(type, options: options) }
        }
        // Unplugging headphones or a Bluetooth device switching off pauses, rather than
        // carrying on out loud through the speaker.
        routeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
        ) { [weak self] note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt)
                .flatMap(AVAudioSession.RouteChangeReason.init(rawValue:))
            guard reason == .oldDeviceUnavailable else { return }
            MainActor.assumeIsolated { self?.pause() }
        }
    }

    /// Pauses for a call, Siri or another app, and resumes afterwards when iOS says it may.
    private func handleInterruption(_ type: AVAudioSession.InterruptionType?,
                                    options: AVAudioSession.InterruptionOptions) {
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

    // MARK: Loading

    /// Loads a folder as the current playlist and seeks to the saved position, paused.
    func load(name: String, folder: URL, chapters loaded: [(chapter: Chapter, url: URL)],
              startIndex: Int, position: TimeInterval) {
        folderURL?.stopAccessingSecurityScopedResource()
        folderURL = folder
        playlistName = name
        chapters = loaded.map { LoadedChapter(chapter: $0.chapter, url: $0.url) }
        navigator = PlaylistNavigator(count: chapters.count, currentIndex: startIndex)
        loadCurrentChapter(at: position)
    }

    private func loadCurrentChapter(at position: TimeInterval = 0) {
        pausedAt = nil
        guard let current = currentChapter else {
            player.replaceCurrentItem(with: nil)
            return
        }
        let item = AVPlayerItem(url: current.url)
        player.replaceCurrentItem(with: item)
        currentTime = position
        duration = 0
        markers = []
        if position > 0 { seek(to: position) }
        observeEnd(of: item)
        prefetchNextChapter()
        // Show the length before Play is pressed; the time observer only runs while playing.
        Task { [weak self] in
            guard let length = try? await item.asset.load(.duration), length.isNumeric,
                  let self, player.currentItem === item, duration == 0 else { return }
            duration = length.seconds
        }
        Task { [weak self] in
            let found = await Self.embeddedMarkers(in: item.asset)
            guard let self, player.currentItem === item else { return }
            markers = found
        }
    }

    /// Reads the chapter markers stored inside an audio file, if any.
    private static func embeddedMarkers(in asset: AVAsset) async -> [EpisodeMarker] {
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

    private func observeEnd(of item: AVPlayerItem) {
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.chapterDidFinish() }
        }
    }

    private func prefetchNextChapter() {
        let next = navigator.currentIndex + 1
        if chapters.indices.contains(next) { FolderAccess.prefetch(chapters[next].url) }
    }

    // MARK: Transport

    func play() {
        guard currentChapter != nil else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        if let pausedAt {
            let rewind = ResumeRewind.seconds(afterPause: Date.now.timeIntervalSince(pausedAt))
            if rewind > 0 { seek(to: max(currentTime - rewind, 0)) }
            self.pausedAt = nil
        }
        player.playImmediately(atRate: rate)
        isPlaying = true
        lastTick = .now
    }

    func pause() {
        if isPlaying { pausedAt = .now }
        player.pause()
        isPlaying = false
        lastTick = nil
    }

    // MARK: Sleep timer

    func setSleepTimer(_ timer: SleepTimer?) {
        sleepTimer = timer
        if case .minutes(let minutes) = timer { sleepRemaining = TimeInterval(minutes * 60) }
        lastTick = isPlaying ? .now : nil
        player.volume = 1
    }

    /// Runs on every time tick, also with the phone locked: counts down, fades out, then pauses.
    private func advanceSleepTimer() {
        guard let sleepTimer, isPlaying else { return }
        let now = Date.now
        if case .minutes = sleepTimer {
            sleepRemaining -= now.timeIntervalSince(lastTick ?? now)
        }
        lastTick = now
        let left = sleepTimeLeft ?? 0
        player.volume = SleepTimer.volume(remaining: left)
        // End of chapter stops in chapterDidFinish; stopping here too would let the end notification play on.
        if left <= 0, sleepTimer != .endOfChapter { sleepTimerFinished() }
    }

    private func sleepTimerFinished() {
        pause()
        sleepTimer = nil
        player.volume = 1
    }

    func seek(to seconds: TimeInterval) {
        pausedAt = nil  // a moment picked by hand plays from exactly there
        currentTime = seconds
        seekCount += 1
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func nextChapter() {
        guard navigator.next() != nil else { return }
        changeChapter()
    }

    func previousChapter() {
        switch navigator.previous(elapsed: currentTime) {
        case .restartCurrent: seek(to: 0)
        case .goTo: changeChapter()
        }
    }

    /// Jumps to a moment in a chapter, by chapter ID, and plays from there.
    @discardableResult
    func jump(toChapterID id: String, at position: TimeInterval) -> Bool {
        guard let index = chapters.firstIndex(where: { $0.id == id }), navigator.jump(to: index) else { return false }
        loadCurrentChapter(at: position)
        play()
        return true
    }

    func playChapter(at index: Int) {
        guard navigator.jump(to: index) else { return }
        changeChapter(forcePlay: true)
    }

    private func changeChapter(forcePlay: Bool = false) {
        let wasPlaying = isPlaying || forcePlay
        loadCurrentChapter()
        if wasPlaying { play() }
    }

    private func chapterDidFinish() {
        if let finished = currentChapter {
            onChapterFinished?(finished.id)
            NotificationCenter.default.post(name: .chapterFinished, object: self)
        }
        if sleepTimer == .endOfChapter {
            // Stop here, with the next chapter ready to resume from its start.
            sleepTimerFinished()
            if navigator.chapterDidFinish() != nil { loadCurrentChapter() } else { seek(to: 0) }
            return
        }
        if navigator.chapterDidFinish() != nil {
            loadCurrentChapter()
            play()
        } else {
            pause()
            seek(to: 0)
        }
    }

    // MARK: Helpers

    private func updateTime(_ time: CMTime) {
        if time.isNumeric { currentTime = time.seconds }
        // Set only on a real change: every assignment wakes whatever watches the duration.
        if let itemDuration = player.currentItem?.duration, itemDuration.isNumeric, duration != itemDuration.seconds {
            duration = itemDuration.seconds
        }
        advanceSleepTimer()
    }

    /// Puts the audio session back into long-form spoken playback (also after recording a voice note).
    static func configurePlaybackSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, policy: .longFormAudio)
    }
}

extension Notification.Name {
    /// Posted by `AudioPlayer` when a chapter plays to its end.
    static let chapterFinished = Notification.Name("LecternChapterFinished")
}

extension AudioPlayer {
    /// The position, read without observing it: for code that must not re-run twice a second.
    var untrackedTime: TimeInterval { player.currentTime().seconds.isFinite ? player.currentTime().seconds : 0 }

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
