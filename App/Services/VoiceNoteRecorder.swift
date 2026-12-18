import AVFoundation
import Observation
import PlayerCore

/// Records one voice note at a time into a temporary file.
@MainActor
@Observable
final class VoiceNoteRecorder {
    enum RecorderError: LocalizedError {
        case permissionDenied
        case couldNotStart

        var errorDescription: String? {
            switch self {
            case .permissionDenied:
                "Lectern needs microphone access to record notes. Turn it on in Settings > Lectern."
            case .couldNotStart:
                "The recording could not start. Try again."
            }
        }
    }

    struct Recording {
        /// A temporary file; the notes store moves it into the playlist folder.
        let url: URL
        let duration: TimeInterval
        let liveWords: [String]
    }

    private(set) var isRecording = false
    private(set) var elapsed: TimeInterval = 0

    @ObservationIgnored private var recorder: AVAudioRecorder?
    /// Hands-free records through this instead, to hear a spoken "skip" live.
    @ObservationIgnored private var capture: LiveCapture?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var fileURL: URL?
    /// Hands-free: called once, when the recording should end (see `HandsFreeListener.End`).
    @ObservationIgnored private var onEnd: ((HandsFreeListener.End) -> Void)?
    @ObservationIgnored private var listener = HandsFreeListener(timing: .answer)
    /// How this recording was started, to record again the same way ("Try again").
    @ObservationIgnored private var started: (onEnd: ((HandsFreeListener.End) -> Void)?, timing: HandsFreeListener.Timing)?

    /// Hands-free is listening for the end of this recording, and whether it has heard the person speak.
    var isHandsFree: Bool { onEnd != nil }
    /// Hands-free with live recognition, so "save", "try again" and "skip" work (shown on the sheet).
    private(set) var isListeningForCommands = false
    var heardSpeech: Bool { listener.spoke }

    private var currentTime: TimeInterval { capture?.currentTime ?? recorder?.currentTime ?? 0 }

    /// `onEnd`: hands-free, the recording ends by itself after the person has spoken and gone quiet
    /// for 3 s, at once on a spoken "skip", or when nothing is said (see `HandsFreeListener`).
    func start(onEnd: ((HandsFreeListener.End) -> Void)? = nil,
               timing: HandsFreeListener.Timing = .answer, stillWanted: () -> Bool = { true }) async throws {
        guard !isRecording else { return }
        let granted = await AVAudioApplication.requestRecordPermission()
        guard !isRecording, stillWanted() else { return }
        guard granted else { throw RecorderError.permissionDenied }
        started = (onEnd, timing)
        try begin(onEnd: onEnd, timing: timing)
    }

    /// "Try again": throws this take away and records again the same way. The recording sheet stays up.
    /// `after`: a pause before the new take, so a cue sound played meanwhile isn't recorded.
    func restart(after pause: Duration = .zero) async throws {
        guard isRecording, let discarded = fileURL, let started else { return }
        finish(stayingOpen: true)
        try? FileManager.default.removeItem(at: discarded)
        try? await Task.sleep(for: pause)
        guard isRecording, fileURL == nil else { return }
        do {
            try begin(onEnd: started.onEnd, timing: started.timing)
        } catch {
            finish()
            throw error
        }
    }

    private func begin(onEnd: ((HandsFreeListener.End) -> Void)?, timing: HandsFreeListener.Timing) throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).m4a")
        // Hands-free records from its own mic, already running since Play so it works on a locked
        // phone (see `HandsFreeMic`); a note tapped while it runs uses it too, not a second mic.
        if onEnd != nil || HandsFreeMic.shared.isRunning, let capture = try? LiveCapture(writingTo: url) {
            self.capture = capture
            if onEnd != nil { Task.detached { await capture.listen() } }
            isListeningForCommands = onEnd != nil && capture.commandsReady
        } else {
            let session = AVAudioSession.sharedInstance()
            // AirPods and other headsets record with their own mic.
            try session.setCategory(.playAndRecord, mode: .spokenAudio,
                                    options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP])
            try session.setActive(true)
            let settings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]
            let recorder = try AVAudioRecorder(url: url, settings: settings)
            recorder.isMeteringEnabled = onEnd != nil
            guard recorder.record() else {
                AudioPlayer.configurePlaybackSession()
                throw RecorderError.couldNotStart
            }
            self.recorder = recorder
        }
        self.onEnd = onEnd
        listener = HandsFreeListener(timing: timing)
        fileURL = url
        elapsed = 0
        isRecording = true
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isRecording else { return }
                self.elapsed = self.currentTime
                self.listen()
            }
        }
    }

    /// Hands-free: asks the listener whether the recording is over, from the level and the live words.
    private func listen() {
        guard let onEnd else { return }
        let level: Float
        if let capture {
            isListeningForCommands = capture.commandsReady
            level = capture.averagePower
        } else if let recorder {
            recorder.updateMeters()
            level = recorder.averagePower(forChannel: 0)
        } else { return }
        guard let end = listener.hear(at: currentTime, level: level, transcripts: capture?.transcripts ?? []) else { return }
        self.onEnd = nil
        onEnd(end)
    }

    /// Stops and keeps the recording. Returns nil if nothing was recorded.
    func stop() -> Recording? {
        guard isRecording, let fileURL else {
            if isRecording { finish() }  // between two takes of "Try again": nothing recorded yet
            return nil
        }
        let liveWords = capture?.transcripts ?? []
        let duration = currentTime
        finish()
        guard duration > 0.3 else {
            try? FileManager.default.removeItem(at: fileURL)
            return nil
        }
        return Recording(url: fileURL, duration: duration, liveWords: liveWords)
    }

    /// Stops and throws the recording away.
    func cancel() {
        guard isRecording, let fileURL else {
            if isRecording { finish() }
            return
        }
        finish()
        try? FileManager.default.removeItem(at: fileURL)
    }

    /// `stayingOpen`: about to record again, so the sheet and the audio session stay as they are.
    private func finish(stayingOpen: Bool = false) {
        recorder?.stop()
        capture?.stop()
        timer?.invalidate()
        timer = nil
        recorder = nil
        capture = nil
        fileURL = nil
        onEnd = nil
        isListeningForCommands = false
        guard !stayingOpen else { return }
        isRecording = false
        started = nil
        AudioPlayer.configurePlaybackSession()
    }
}

