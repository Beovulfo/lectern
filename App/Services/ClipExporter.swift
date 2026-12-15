import AVFoundation
import PlayerCore

/// Cuts part of an episode into a standalone .m4a file on the phone, ready to share.
enum ClipExporter {
    enum ExportError: LocalizedError {
        case cannotExport

        var errorDescription: String? { "This file can't be cut into a clip." }
    }

    /// Writes the clip to a temporary folder and returns its URL.
    static func export(from source: URL, range: ClipRange, episodeTitle: String) async throws -> URL {
        let asset = AVURLAsset(url: source)
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw ExportError.cannotExport
        }
        session.timeRange = CMTimeRange(
            start: CMTime(seconds: range.start, preferredTimescale: 600),
            end: CMTime(seconds: range.end, preferredTimescale: 600)
        )
        let folder = FileManager.default.temporaryDirectory.appending(path: "Clips", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let output = folder.appending(path: range.fileName(episodeTitle: episodeTitle))
        try? FileManager.default.removeItem(at: output)
        session.metadata = metadata(episodeTitle: episodeTitle)
        try await session.export(to: output, as: .m4a)
        return output
    }

    /// Title and comment that players and chats show for the file, with the credit.
    private static func metadata(episodeTitle: String) -> [AVMetadataItem] {
        let values: [(AVMetadataIdentifier, String)] = [
            (.commonIdentifierTitle, "\(episodeTitle) · Lectern"),
            (.iTunesMetadataUserComment, ShareCredit.line),
            (.commonIdentifierSoftware, "Lectern")
        ]
        return values.map { identifier, value in
            let item = AVMutableMetadataItem()
            item.identifier = identifier
            item.value = value as NSString
            item.extendedLanguageTag = "und"
            return item
        }
    }
}
