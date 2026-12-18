import AVFoundation
import PlayerCore
import Speech

/// Hands-free recording: writes the hands-free mic (see `HandsFreeMic`) to a file, measures how
/// loud it is, and recognises the words live on the device, so a spoken "skip" or "next" is acted
/// on at once instead of after the recording has ended and been transcribed. Used while hands-free
/// is on; otherwise a note recorded with a tap uses AVAudioRecorder.
final class LiveCapture: @unchecked Sendable {
    private let mic = HandsFreeMic.shared
    private let inputFormat: AVAudioFormat
    private let lock = NSLock()
    private var file: AVAudioFile?
    private var level: Float = -160
    private var frames: AVAudioFramePosition = 0
    private var feeds: [Feed] = []
    private var activeRecognizers = 0
    var commandsReady: Bool { fakeWords != nil || lock.withLock { activeRecognizers > 0 } }
    private var heard: [String] = []
    private var listening: [Task<Void, Never>] = []
    private var analyzers: [SpeechAnalyzer] = []
    private var stopped = false
    private var attaching = true
    /// Sound from before the recognisers were ready (they start a moment after the mic), handed to
    /// them when they attach, so a "skip" said right at the chime isn't lost. At most 10 s.
    private var early: [AVAudioPCMBuffer] = []

    /// Starts recording at once, from the running mic (or starts it, which only works in the
    /// foreground); live recognition joins a moment later (see `listen`).
    init(writingTo url: URL) throws {
        let format = try mic.start()
        inputFormat = format
        file = try AVAudioFile(forWriting: url, settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: format.channelCount,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ], commonFormat: format.commonFormat, interleaved: format.isInterleaved)
        mic.setSink { [weak self] buffer in self?.take(buffer) }
        if let words = UITestSupport.liveWords {
            fakeWords = Self.takes < words.count ? words[Self.takes] : ""
            Self.takes += 1
        }
    }

    /// Seconds recorded so far.
    var currentTime: TimeInterval {
        lock.withLock { Double(frames) } / inputFormat.sampleRate
    }

    /// The loudness of the latest stretch, in dBFS.
    var averagePower: Float { lock.withLock { level } }

    /// What each language's recogniser has heard so far.
    var transcripts: [String] {
        if let fake = fakeWords { return currentTime >= 1.5 && !fake.isEmpty ? [fake] : [] }
        return lock.withLock { heard.filter { !$0.isEmpty } }
    }

    /// UI tests: the words this take "says" (see `UITestSupport.liveWords`), from 1.5 s in.
    private var fakeWords: String?
    nonisolated(unsafe) private static var takes = 0

    /// The languages listened in: the person's first language, plus English, whose "skip", "save" and
    /// "try again" are the commands Lectern shows, or else their second language.
    static func languages() async -> [Locale] {
        let candidates = await SpeechLanguage.candidates()
        guard let first = candidates.first else { return [] }
        if first.language.languageCode == .english { return Array(candidates.prefix(2)) }
        let english = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en-US"))
        return [first] + [english ?? candidates.dropFirst().first].compactMap { $0 }
    }

    /// Recognises speech live in the person's language and English (see `languages`). Languages whose
    /// speech model isn't on the phone are left out rather than downloaded mid-answer.
    func listen() async {
        defer {
            lock.withLock {
                attaching = false
                early.removeAll()
            }
        }
        for locale in await Self.languages() {
            guard !lock.withLock({ stopped }) else { return }
            let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [],
                                                reportingOptions: [.volatileResults], attributeOptions: [])
            guard case .installed = await AssetInventory.status(forModules: [transcriber]),
                  let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]),
                  let converter = AVAudioConverter(from: inputFormat, to: format)
            else { continue }
            let (stream, continuation) = AsyncStream.makeStream(of: AnalyzerInput.self)
            let analyzer = SpeechAnalyzer(modules: [transcriber])
            do { try await analyzer.start(inputSequence: stream) } catch { continue }
            let slot: Int? = lock.withLock {
                guard !stopped else { return nil }
                activeRecognizers += 1
                heard.append("")
                let feed = Feed(converter: converter, format: format, continuation: continuation)
                early.forEach(feed.send)
                feeds.append(feed)
                analyzers.append(analyzer)
                return heard.count - 1
            }
            guard let slot else {
                continuation.finish()
                await analyzer.cancelAndFinishNow()
                return
            }
            let task = Task { [weak self] in
                defer { self?.recognizerEnded() }
                var final = ""
                do {
                    for try await result in transcriber.results {
                        let text = String(result.text.characters)
                        let now = [final, text].filter { !$0.isEmpty }.joined(separator: " ")
                        if result.isFinal { final = now }
                        self?.lock.withLock { self?.heard[slot] = now }
                    }
                } catch {}
            }
            lock.withLock { listening.append(task) }
        }
    }

    private func recognizerEnded() {
        lock.withLock { activeRecognizers -= 1 }
    }

    /// Stops recording and listening, and closes the file so it can be moved or deleted.
    /// The mic keeps running for the next pause while hands-free is on.
    func stop() {
        mic.setSink(nil)
        let (feeds, analyzers, listening) = lock.withLock {
            stopped = true
            early.removeAll()
            file = nil  // closes it
            return (self.feeds, self.analyzers, self.listening)
        }
        feeds.forEach { $0.continuation.finish() }
        listening.forEach { $0.cancel() }
        for analyzer in analyzers {
            Task { await analyzer.cancelAndFinishNow() }
        }
    }

    // MARK: Audio thread

    private func take(_ buffer: AVAudioPCMBuffer) {
        let feeds: [Feed] = lock.withLock {
            guard let file, !stopped else { return [] }
            try? file.write(from: buffer)
            frames += AVAudioFramePosition(buffer.frameLength)
            level = Self.power(of: buffer)
            if attaching, Double(frames) / inputFormat.sampleRate < 10, let copy = Self.copy(buffer) {
                early.append(copy)
            }
            return self.feeds
        }
        feeds.forEach { $0.send(buffer) }
    }

    /// The tap's buffer is reused by the engine, so early sound is kept as a copy.
    private static func copy(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let copy = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameLength),
              let from = buffer.floatChannelData, let to = copy.floatChannelData else { return nil }
        copy.frameLength = buffer.frameLength
        for channel in 0..<Int(buffer.format.channelCount) {
            to[channel].update(from: from[channel], count: Int(buffer.frameLength))
        }
        return copy
    }

    /// Root-mean-square loudness of the first channel, in dBFS, like AVAudioRecorder's average power.
    private static func power(of buffer: AVAudioPCMBuffer) -> Float {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return -160 }
        var sum: Float = 0
        for index in 0..<Int(buffer.frameLength) { sum += samples[index] * samples[index] }
        let rms = (sum / Float(buffer.frameLength)).squareRoot()
        return rms > 0 ? max(-160, 20 * log10(rms)) : -160
    }

    /// Converts the mic's audio to the format the speech recogniser wants and hands it over.
    private final class Feed: @unchecked Sendable {
        let converter: AVAudioConverter
        let format: AVAudioFormat
        let continuation: AsyncStream<AnalyzerInput>.Continuation

        init(converter: AVAudioConverter, format: AVAudioFormat, continuation: AsyncStream<AnalyzerInput>.Continuation) {
            self.converter = converter
            self.format = format
            self.continuation = continuation
        }

        func send(_ buffer: AVAudioPCMBuffer) {
            let ratio = format.sampleRate / buffer.format.sampleRate
            let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 16
            guard let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return }
            var given = false
            var error: NSError?
            converter.convert(to: output, error: &error) { _, status in
                if given {
                    status.pointee = .noDataNow
                    return nil
                }
                given = true
                status.pointee = .haveData
                return buffer
            }
            if error == nil, output.frameLength > 0 { continuation.yield(AnalyzerInput(buffer: output)) }
        }
    }
}

