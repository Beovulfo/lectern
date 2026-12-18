import AVFoundation
import Foundation
import PlayerCore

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

    /// With `-uitestTranscript "words"`, every voice note is transcribed as those words.
    static var fakeTranscript: String? {
        isActive ? UserDefaults.standard.string(forKey: "uitestTranscript") : nil
    }

    /// With `-uitestMicFiles "/path/a.aiff,/path/b.aiff"`, hands-free hears these recordings instead of
    /// the mic, one per take, then silence: the real level, live speech recognition and voice commands
    /// run on them (see `HandsFreeMic`). An empty entry is a take of silence.
    static var micFiles: [String]? {
        guard isActive, let list = UserDefaults.standard.string(forKey: "uitestMicFiles") else { return nil }
        return list.components(separatedBy: ",")
    }

    /// With `-uitestLiveWords "Skip.|Try again.|…"`, what the live recogniser "hears" in each hands-free
    /// take, one entry per take: the simulator has no speech recognition, so UI tests give the words.
    static var liveWords: [String]? {
        guard isActive, let list = UserDefaults.standard.string(forKey: "uitestLiveWords") else { return nil }
        return list.components(separatedBy: "|")
    }

    /// Writes the sample folder and returns a playlist pointing at it.
    @MainActor
    static func makeSamplePlaylist() -> PlaylistRecord? {
        let folder = URL.temporaryDirectory.appending(path: sampleFolderName, directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: folder)
        let tracks = ["01 Welcome.wav", "Part 1/01 Retrieval.wav", "Part 1/02 Review.wav"]
        do {
            for track in tracks {
                try writeSilence(seconds: 20, to: folder.appending(path: track))
            }
            // Topics for the first chapter, as a topic file next to it.
            let topics = [EpisodeMarker(title: "Hello", start: 0), EpisodeMarker(title: "How it works", start: 7),
                          EpisodeMarker(title: "Next steps", start: 14)]
            try TopicFile.webVTT(topics, duration: 20)
                .write(to: folder.appending(path: "01 Welcome.chapters.vtt"), atomically: true, encoding: .utf8)
            let bookmark = try FolderAccess.makeBookmark(for: folder)
            return PlaylistRecord(name: sampleFolderName, bookmarkData: bookmark)
        } catch {
            return nil
        }
    }

    /// With this argument too, the library opens "Add Folders" on sample folders, as if several were picked.
    static let batchArgument = "-uitest-add-folders"

    static var isBatchActive: Bool { isActive && ProcessInfo.processInfo.arguments.contains(batchArgument) }

    /// With this argument instead, the library adds the sample "Courses" folder, as if picked alone in Files.
    static let parentArgument = "-uitest-add-parent"

    static var isParentActive: Bool { isActive && ProcessInfo.processInfo.arguments.contains(parentArgument) }

    /// Sample course folders for "Add Folders": two ready, one with a name already in the library,
    /// one already added and one without audio.
    static func makeSampleFolders() -> [URL] {
        let root = URL.temporaryDirectory.appending(path: "Courses", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: root)
        let folders: [(String, Int)] = [("Biology", 3), ("Physics", 2), (sampleFolderName, 2), ("Notes", 0)]
        return folders.compactMap { name, episodes in
            let folder = root.appending(path: name, directoryHint: .isDirectory)
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                for index in 0..<episodes {
                    // Real audio containers exercise format discovery in the batch import UI.
                    let ext = ["wav", "aiff", "caf"][index % 3]
                    try writeSilence(seconds: 5, to: folder.appending(path: "0\(index + 1) Lecture.\(ext)"))
                }
                // Sidecars and unsupported audio must never increase the episode count.
                try Data().write(to: folder.appending(path: "01 Lecture.vtt"))
                try Data().write(to: folder.appending(path: "Unsupported.ogg"))
                return folder
            } catch {
                return nil
            }
        } + [URL.temporaryDirectory.appending(path: sampleFolderName, directoryHint: .isDirectory)]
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
