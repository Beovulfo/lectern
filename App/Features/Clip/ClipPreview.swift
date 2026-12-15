import AVFoundation
import Observation
import PlayerCore

/// Plays a few seconds at the start or end of the clip on its own player, so the main
/// player keeps its place, and stops by itself.
@MainActor
@Observable
final class ClipPreview {
    enum Edge { case start, end }

    static let length: TimeInterval = 5

    private(set) var playing: Edge?
    @ObservationIgnored private var player: AVPlayer?
    @ObservationIgnored private var stopTask: Task<Void, Never>?

    func play(_ edge: Edge, of url: URL, range: ClipRange) {
        stop()
        let start = edge == .start ? range.start : max(range.start, range.end - Self.length)
        let end = edge == .start ? min(range.end, range.start + Self.length) : range.end
        let player = AVPlayer(url: url)
        self.player = player
        player.seek(to: CMTime(seconds: start, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        player.play()
        playing = edge
        stopTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(end - start))
            guard !Task.isCancelled else { return }
            self?.stop()
        }
    }

    func stop() {
        stopTask?.cancel()
        stopTask = nil
        player?.pause()
        player = nil
        playing = nil
    }
}
