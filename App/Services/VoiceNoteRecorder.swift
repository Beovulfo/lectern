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

    func start() async throws {
        guard !isRecording else { return }
        guard await AVAudioApplication.requestRecordPermission() else { throw RecorderError.permissionDenied }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker])
        try session.setActive(true)

        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]
        let recorder = try AVAudioRecorder(url: url, settings: settings)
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
            }
        }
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
        isRecording = false
        AudioPlayer.configurePlaybackSession()
    }
}
