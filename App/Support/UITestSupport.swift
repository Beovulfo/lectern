import AVFoundation
import Foundation

/// Lets UI tests run without the Files picker: launched with `-uitest-sample`, the app starts with an
/// empty in-memory library plus one sample playlist of short silent tracks, one of them in a subfolder.
enum UITestSupport {
    static let launchArgument = "-uitest-sample"
    static let sampleFolderName = "LecternSample"

    static var isActive: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains(launchArgument)
        #else
        false
        #endif
    }

    /// Writes the sample folder and returns a playlist pointing at it.
    @MainActor
    static func makeSamplePlaylist() -> PlaylistRecord? {
        let folder = URL.temporaryDirectory.appending(path: sampleFolderName, directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: folder)
        let tracks = ["01 Welcome.wav", "Part 1/01 Recall.wav", "Part 1/02 Review.wav"]
        do {
            for track in tracks {
                try writeSilence(seconds: 20, to: folder.appending(path: track))
            }
            let bookmark = try FolderAccess.makeBookmark(for: folder)
            return PlaylistRecord(name: sampleFolderName, bookmarkData: bookmark)
        } catch {
            return nil
        }
    }

    private static func writeSilence(seconds: Double, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 8_000, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format,
                                            frameCapacity: AVAudioFrameCount(seconds * format.sampleRate))
        else { return }
        buffer.frameLength = buffer.frameCapacity  // zero-filled: silence
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        try file.write(from: buffer)
    }
}
