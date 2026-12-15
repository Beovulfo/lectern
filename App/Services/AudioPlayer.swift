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
    private(set) var duration: TimeInterval = 0
    var rate: Float = 1.0 {
        didSet { if isPlaying { player.rate = rate } }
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
            MainActor.assumeIsolated {
                if type == .began { self?.pause() }
            }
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
        guard let current = currentChapter else {
            player.replaceCurrentItem(with: nil)
            return
        }
        let item = AVPlayerItem(url: current.url)
        player.replaceCurrentItem(with: item)
        currentTime = position
        duration = 0
        if position > 0 { seek(to: position) }
        observeEnd(of: item)
        prefetchNextChapter()
        // Show the length before Play is pressed; the time observer only runs while playing.
        Task { [weak self] in
            guard let length = try? await item.asset.load(.duration), length.isNumeric,
                  let self, player.currentItem === item, duration == 0 else { return }
            duration = length.seconds
        }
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
        player.playImmediately(atRate: rate)
        isPlaying = true
    }

    func pause() {
        player.pause()
        isPlaying = false
    }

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

    func seek(to seconds: TimeInterval) {
        currentTime = seconds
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
        if let itemDuration = player.currentItem?.duration, itemDuration.isNumeric {
            duration = itemDuration.seconds
        }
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
