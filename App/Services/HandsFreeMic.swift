import AVFoundation

/// The mic for hands-free listening.
///
/// iOS lets an app start the mic only while it is in the foreground ("Audio recording must begin
/// when the app is in the foreground", Apple). Hands-free used to start it at the pause, which
/// with the phone locked is the background: iOS refused, and Lectern played its "moving on" tone
/// at once, so the person heard two pings and had no time to speak. Now, with hands-free on, the
/// mic starts when playback starts (Play tapped with the phone in hand) and keeps running, its
/// sound thrown away, until a pause records from it. iOS shows the orange mic dot meanwhile.
/// It stops when hands-free is turned off, or after playback has stayed paused for a while.
final class HandsFreeMic: @unchecked Sendable {
    static let shared = HandsFreeMic()

    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var sink: (@Sendable (AVAudioPCMBuffer) -> Void)?
    private var format: AVAudioFormat?

    var isRunning: Bool { engine.isRunning || lock.withLock { fake != nil } }
    /// UI tests: recordings played in place of the mic (see `UITestSupport.micFiles`).
    private var fake: FakeMic?
    /// Whether a recording is taking the sound now.
    var isCapturing: Bool { lock.withLock { sink != nil } }

    /// Starts the mic, or returns the running one's format. Throws where iOS refuses, such as in
    /// the background or without permission.
    func start() throws -> AVAudioFormat {
        if isRunning, let running = lock.withLock({ self.format }) { return running }
        if let files = UITestSupport.micFiles {
            let fake = try FakeMic(files: files)
            lock.withLock {
                self.fake = fake
                self.format = fake.format
            }
            return fake.format
        }
        let session = AVAudioSession.sharedInstance()
        // AirPods and other headsets record with their own mic.
        try session.setCategory(.playAndRecord, mode: .spokenAudio,
                                options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP])
        try session.setActive(true)
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw CocoaError(.featureUnsupported) }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 4096, format: format, block: tap)
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw error
        }
        lock.withLock { self.format = format }
        return format
    }

    /// Sends the mic's sound to a recording, or nowhere (nil).
    func setSink(_ sink: (@Sendable (AVAudioPCMBuffer) -> Void)?) {
        let fake = lock.withLock {
            self.sink = sink
            return self.fake
        }
        if let sink { fake?.play(to: sink) } else { fake?.stopPlaying() }
    }

    /// Stops the mic. The caller puts the audio session back to playback.
    func stop() {
        let fake = lock.withLock {
            sink = nil
            format = nil
            defer { self.fake = nil }
            return self.fake
        }
        fake?.stopPlaying()
        guard engine.isRunning else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }

    /// Runs on the audio thread: hands the sound to the recording, if any.
    private var tap: AVAudioNodeTapBlock {
        { [weak self] buffer, _ in
            guard let self else { return }
            let sink = lock.withLock { self.sink }
            sink?(buffer)
        }
    }
}

/// UI tests only: plays recordings, one per take, as if they came from the mic, at real speed, then
/// silence until the take ends.
private final class FakeMic: @unchecked Sendable {
    let format: AVAudioFormat
    private let files: [String]
    private let lock = NSLock()
    private var next = 0
    private var playing: Thread?

    init(files: [String]) throws {
        self.files = files
        let first = files.first { !$0.isEmpty }
        format = try first.map { try AVAudioFile(forReading: URL(filePath: $0)).processingFormat }
            ?? AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1)!
    }

    func play(to sink: @escaping @Sendable (AVAudioPCMBuffer) -> Void) {
        stopPlaying()
        let path: String? = lock.withLock {
            defer { next += 1 }
            return next < files.count ? files[next] : nil
        }
        let thread = Thread { [self] in
            let file = path.flatMap { $0.isEmpty ? nil : try? AVAudioFile(forReading: URL(filePath: $0)) }
            let chunk = AVAudioFrameCount(format.sampleRate / 10)
            while !Thread.current.isCancelled {
                guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunk) else { return }
                if let file, file.framePosition < file.length {
                    try? file.read(into: buffer, frameCount: chunk)
                } else {
                    buffer.frameLength = chunk
                    for channel in 0..<Int(format.channelCount) {  // silence
                        buffer.floatChannelData?[channel].update(repeating: 0, count: Int(chunk))
                    }
                }
                sink(buffer)
                Thread.sleep(forTimeInterval: 0.1)
            }
        }
        lock.withLock { playing = thread }
        thread.start()
    }

    func stopPlaying() {
        lock.withLock {
            playing?.cancel()
            playing = nil
        }
    }
}
