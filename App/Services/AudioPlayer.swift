import AVFoundation
import Observation
import PlayerCore
import UIKit

/// Plays a playlist's chapters in order. The single source of playback state for the UI and lock screen.
@MainActor
@Observable
final class AudioPlayer {
    private(set) var playlistName = ""
    private(set) var chapters: [LoadedChapter] = []
    private(set) var navigator = PlaylistNavigator(count: 0)
    private(set) var isPlaying = false
    private(set) var currentTime: TimeInterval = 0 { didSet { updateCurrentTopic() } }
    /// Goes up on every seek, so the lock screen can follow jumps without watching the time.
    private(set) var seekCount = 0
    private(set) var duration: TimeInterval = 0
    /// The current episode's topics: from "Episode.chapters.vtt" (see `TopicFiles`), or else the
    /// chapters embedded in the file (common in .m4b audiobooks); empty when it has none.
    private(set) var markers: [EpisodeMarker] = [] { didSet { updateCurrentTopic() } }
    /// The index in `markers` of the topic playing now. Changes only when the topic does, so the
    /// lock screen can show it without following the time.
    private(set) var currentTopic: Int?
    /// Recall: the mode, remembered between launches, and the question waiting and answers given.
    /// Answers are kept between launches too, with no time limit, so they can still be
    /// sent to an AI after iOS has closed the app, for example once an episode ended in the pocket.
    var quiz = AudioPlayer.savedQuiz() { didSet { saveAnswers(changedFrom: oldValue) } }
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

    /// Called as playback leaves a chapter: another chapter, or another playlist.
    @ObservationIgnored var onChapterLeft: ((ChapterStop) -> Void)?
    /// Where to start a chapter that is moved to without a position: its resume point, or 0.
    @ObservationIgnored var resumePosition: ((_ playlist: String, _ chapterID: String) -> TimeInterval)?
    /// The playlist and chapter in the player item, to report on leaving it.
    @ObservationIgnored private var loadedKey: (playlist: String, chapterID: String)?
    /// Whether the 95% mark has been reported for the current pass through the chapter.
    @ObservationIgnored private var reportedListened = false

    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var endObserver: NSObjectProtocol?
    @ObservationIgnored private var interruptionObserver: NSObjectProtocol?
    @ObservationIgnored private var routeObserver: NSObjectProtocol?
    /// When playback was last paused, to step back a little on resume.
    @ObservationIgnored private var pausedAt: Date?
    /// Whether audio was playing when a call or another app interrupted it.
    @ObservationIgnored var resumeAfterInterruption = false
    /// The open playlist folder; security-scoped access stays on while it is loaded.
    @ObservationIgnored private(set) var folderURL: URL?
    /// Every folder of the open playlist; access to them stays on while it is loaded.
    @ObservationIgnored private var openFolders: PlaylistFolders?
    /// The playlist's artwork and its pictures, read again each time a playlist loads.
    private let artworkCache = ArtworkCache()
    /// Goes up when the artwork changes while playing, so the player and lock screen redraw it.
    private(set) var artworkVersion = 0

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

    // MARK: Loading

    /// Loads a playlist's folders as the current playlist and seeks to the saved position, paused.
    func load(name: String, folders: PlaylistFolders, chapters loaded: [(chapter: Chapter, url: URL)],
              startIndex: Int, position: TimeInterval, artwork: PlaylistArtwork = .automatic) {
        openFolders?.stopAccessing()
        openFolders = folders
        folderURL = folders.primary
        artworkCache.reset(for: artwork)
        playlistName = name
        chapters = loaded.map { LoadedChapter(chapter: $0.chapter, url: $0.url) }
        navigator = PlaylistNavigator(count: chapters.count, currentIndex: startIndex)
        loadCurrentChapter(at: position)
    }

    /// Puts the current chapter in the player at `position`, or at its resume point when nil.
    private func loadCurrentChapter(at requested: TimeInterval? = nil) {
        pausedAt = nil
        if let loadedKey {
            onChapterLeft?(ChapterStop(playlist: loadedKey.playlist, chapterID: loadedKey.chapterID,
                                       position: currentTime, duration: duration))
        }
        reportedListened = false
        guard let current = currentChapter else {
            loadedKey = nil
            player.replaceCurrentItem(with: nil)
            return
        }
        loadedKey = (playlistName, current.id)
        let position = requested ?? resumePosition?(playlistName, current.id) ?? 0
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
        loadTopics(of: item, audio: current.url)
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
        // At the episode's last pause (a second before its end) or its held end, finish it, then play:
        // the next episode, or the last one again. Playing the last second seemed to do nothing.
        let atLastPause = quiz.showsResults && quiz.askedEndOf == currentChapter?.id && duration - currentTime < 1.5
        if quiz.waitsAtEnd || atLastPause {
            finishHeldEpisode()
            if isPlaying { return }
        }
        endQuizPause()  // playing on skips the question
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
        if quiz.waitsAtEnd { quiz.waitsAtEnd = false }  // no longer at the end of the episode
        // Back before the last pause (a replay): its end asks again if the pause is missed.
        if quiz.askedEndOf != nil, seconds < duration - 1.5 { quiz.askedEndOf = nil }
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

    /// Plays a chapter picked from a list: from its resume point, or carrying on if it is the current one.
    func playChapter(at index: Int) {
        if index == navigator.currentIndex, currentChapter != nil {
            navigator.jump(to: index)  // ends a focused run when the chapter is outside it
            // Picked again after hearing it to the end: from the top.
            if ChapterProgress.isListened(position: currentTime, duration: duration) { seek(to: 0) }
            play()
            return
        }
        guard navigator.jump(to: index) else { return }
        changeChapter(forcePlay: true)
    }

    /// "Play what's left": plays only these chapters, in order, from the first one's resume point.
    func playFocused(_ indices: [Int]) {
        let before = navigator.currentIndex
        guard let first = navigator.startFocus(indices) else { return }
        if first == before, currentChapter != nil {
            play()
        } else {
            changeChapter(forcePlay: true)
        }
    }

    /// Goes back to playing every chapter; playback carries on where it is.
    func endFocus() { navigator.endFocus() }

    /// "Mark all unlistened": back to the first chapter, from its start, without recording where
    /// the current one was. Keeps playing if it was.
    func startFreshPass() {
        guard !chapters.isEmpty else { return }
        let wasPlaying = isPlaying
        loadedKey = nil
        navigator.endFocus()
        navigator.jump(to: 0)
        loadCurrentChapter(at: 0)
        if wasPlaying { play() }
    }

    private func changeChapter(forcePlay: Bool = false) {
        let wasPlaying = isPlaying || forcePlay
        loadCurrentChapter()
        if wasPlaying { play() }
    }

    // MARK: Helpers

    private func updateTime(_ time: CMTime) {
        let before = currentTime
        if time.isNumeric { currentTime = time.seconds }
        if isPlaying { askAfterTopic(from: before) }
        // Set only on a real change: every assignment wakes whatever watches the duration.
        if let itemDuration = player.currentItem?.duration, itemDuration.isNumeric, duration != itemDuration.seconds {
            duration = itemDuration.seconds
        }
        if ChapterProgress.isListened(position: currentTime, duration: duration) {
            if isPlaying { reportListened() }
        } else {
            reportedListened = false  // moved back before 95%: playing on to it counts again
        }
        advanceSleepTimer()
    }

    /// Tells the app the current chapter has been listened to, once per pass.
    private func reportListened() {
        guard !reportedListened, let current = currentChapter else { return }
        reportedListened = true
        NotificationCenter.default.post(name: .chapterListened, object: self, userInfo: [
            ChapterListenedKey.playlist: playlistName, ChapterListenedKey.chapterID: current.id
        ])
    }

    /// Puts the audio session back into long-form spoken playback (also after recording a voice note).
    static func configurePlaybackSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, policy: .longFormAudio)
    }
}

extension AudioPlayer {
    /// The episode played to its end: held for an open pause (`holdsForPauseAtEnd`), else moves on.
    fileprivate func chapterDidFinish() {
        reportListened()  // normally at 95% already; this covers files whose length was never known
        if !holdsForPauseAtEnd() { advanceAfterEnd() }
    }

    /// Moves on after an episode's end: stops for the sleep timer, plays the next, or stops at the last.
    func advanceAfterEnd() {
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

    /// The position, read without observing it: for code that must not re-run twice a second.
    var untrackedTime: TimeInterval { player.currentTime().seconds.isFinite ? player.currentTime().seconds : 0 }
}

extension AudioPlayer {
    /// Artwork chosen in the player: shown at once, and on the lock screen.
    func changeArtwork(_ artwork: PlaylistArtwork) {
        artworkCache.reset(for: artwork)
        artworkVersion += 1
    }

    /// A chapter's artwork picture, or nil for the Lectern mark. With automatic artwork it is the
    /// cover in the episode's own folder (a subfolder), else in the folder of the source it comes
    /// from: in a combined playlist that is its own show, never another show's cover.
    func artworkImage(for chapter: LoadedChapter) -> UIImage? {
        _ = artworkVersion
        guard case .automatic = artworkCache.artwork else { return artworkCache.chosenImage }
        let episodeFolder = chapter.url.deletingLastPathComponent()
        if let cached = artworkCache.covers[episodeFolder] { return cached }
        var folders = [episodeFolder]
        if let source = openFolders?.location(ofChapterID: chapter.id)?.folder ?? folderURL,
           source.standardizedFileURL != episodeFolder.standardizedFileURL {
            folders.append(source)
        }
        let image = ArtworkImages.image(for: .automatic, folders: folders)
        artworkCache.covers[episodeFolder] = image
        return image
    }
}

extension AudioPlayer {
    /// The episode's topics (see `TopicFiles`): a topic file wins over chapters embedded in the audio.
    fileprivate func loadTopics(of item: AVPlayerItem, audio: URL) {
        // A question, the results and a held end belong to their episode, not the next one picked.
        if quiz.prompt != nil { quiz.prompt = nil }
        if quiz.askedEndOf != nil { quiz.askedEndOf = nil }
        if quiz.showsResults { quiz.showsResults = false }
        if quiz.waitsAtEnd { quiz.waitsAtEnd = false }
        Task { [weak self] in
            let fromFile = TopicFiles.topics(for: audio)  // a few lines of text
            let found = fromFile.isEmpty ? await Self.embeddedMarkers(in: item.asset) : fromFile
            guard let self, player.currentItem === item else { return }
            markers = found
        }
    }

    fileprivate func updateCurrentTopic() {
        let index = EpisodeMarkers.current(in: markers, at: currentTime)
        if index != currentTopic { currentTopic = index }
    }

    /// Shows topics just saved for the current episode (for example pasted from an AI app).
    func showTopics(_ topics: [EpisodeMarker], for audio: URL) {
        guard currentChapter?.url == audio else { return }
        markers = topics
    }
}
