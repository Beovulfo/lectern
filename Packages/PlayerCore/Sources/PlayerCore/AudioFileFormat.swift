import Foundation
import UniformTypeIdentifiers

/// The filename formats Lectern expects AVFoundation to handle. This is a discovery filter;
/// whether a particular file can play still depends on its contents and codecs.
enum AudioFileFormat {
    // Keep common formats deterministic even if the system type registry is unavailable.
    // MP4, MOV and related containers may carry an audio track.
    static let supportedExtensions: Set<String> = [
        "mp3", "m4a", "m4b", "aac", "wav", "aiff", "aif", "caf", "flac", "alac", "amr", "ac3", "mp2",
        "mp4", "m4v", "mov", "3gp", "3g2"
    ]

    // Do not admit these merely because the system classifies them as audio.
    static let unsupportedExtensions: Set<String> = ["ogg", "oga", "opus", "spx", "wma", "mka", "webm", "ape"]

    static func canImport(
        extension ext: String,
        systemRecognizesAudio: (String) -> Bool = { UTType(filenameExtension: $0)?.conforms(to: .audio) == true }
    ) -> Bool {
        let normalized = ext.lowercased()
        guard !normalized.isEmpty, !unsupportedExtensions.contains(normalized) else { return false }
        return supportedExtensions.contains(normalized) || systemRecognizesAudio(normalized)
    }
}
