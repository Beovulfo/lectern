import AVFoundation
import Observation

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
    }

    private(set) var isRecording = false
    private(set) var elapsed: TimeInterval = 0

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var fileURL: URL?
    /// Hands-free: called once the person has spoken and gone quiet (true), or said nothing (false).
    @ObservationIgnored private var onSilence: ((_ spoke: Bool) -> Void)?
    @ObservationIgnored private var lastSound: TimeInterval = 0
    @ObservationIgnored private var spoke = false
    @ObservationIgnored private var speechTime: TimeInterval = 0
    @ObservationIgnored private var handsFree = HandsFree.answer

    /// How hands-free listening ends: after this much quiet once the person has spoken, or this long at most.
    struct HandsFree {
        var quiet: TimeInterval
        var longest: TimeInterval
        /// A quiz answer: short, so playback goes on quickly.
        static let answer = HandsFree(quiet: 2, longest: 90)
        /// A note: room to pause and think mid-sentence, and to say more.
        static let note = HandsFree(quiet: 2.6, longest: 180)
    }

    /// `onSilence`: stop by itself, hands-free (see the property).
    func start(onSilence: ((_ spoke: Bool) -> Void)? = nil, handsFree: HandsFree = .answer) async throws {
        guard !isRecording else { return }
        guard await AVAudioApplication.requestRecordPermission() else { throw RecorderError.permissionDenied }

        let session = AVAudioSession.sharedInstance()
        // AirPods and other headsets record with their own mic.
        try session.setCategory(.playAndRecord, mode: .spokenAudio,
                                options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP])
        try session.setActive(true)

        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]
        let recorder = try AVAudioRecorder(url: url, settings: settings)
        recorder.isMeteringEnabled = onSilence != nil
        self.onSilence = onSilence
        self.handsFree = handsFree
        spoke = false
        speechTime = 0
        lastSound = 0
        guard recorder.record() else {
            AudioPlayer.configurePlaybackSession()
            throw RecorderError.couldNotStart
        }

        self.recorder = recorder
        fileURL = url
        elapsed = 0
        isRecording = true
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let recorder = self.recorder else { return }
                self.elapsed = recorder.currentTime
                self.listenForSilence(recorder)
            }
        }
    }

    /// Hands-free: quiet after speaking ends the recording; 6 s with nothing said gives up. Speech
    /// counts after about half a second of voice, so a cough or a bump doesn't.
    private func listenForSilence(_ recorder: AVAudioRecorder) {
        guard let onSilence else { return }
        recorder.updateMeters()
        if recorder.averagePower(forChannel: 0) > -38 {
            speechTime += 0.2
            lastSound = recorder.currentTime
            if speechTime >= 0.4 { spoke = true }
        }
        let done = spoke ? recorder.currentTime - lastSound > handsFree.quiet : recorder.currentTime - lastSound > 6
        guard done || recorder.currentTime > handsFree.longest else { return }
        self.onSilence = nil
        onSilence(spoke)
    }

    /// Stops and keeps the recording. Returns nil if nothing was recorded.
    func stop() -> Recording? {
        guard let recorder, let fileURL else { return nil }
        let duration = recorder.currentTime
        finish(recorder)
        guard duration > 0.3 else {
            try? FileManager.default.removeItem(at: fileURL)
            return nil
        }
        return Recording(url: fileURL, duration: duration)
    }

    /// Stops and throws the recording away.
    func cancel() {
        guard let recorder else { return }
        finish(recorder)
        recorder.deleteRecording()
    }

    private func finish(_ recorder: AVAudioRecorder) {
        recorder.stop()
        timer?.invalidate()
        timer = nil
        self.recorder = nil
        fileURL = nil
        onSilence = nil
        isRecording = false
        AudioPlayer.configurePlaybackSession()
    }
}
