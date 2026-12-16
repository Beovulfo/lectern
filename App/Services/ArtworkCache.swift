import Foundation
import UIKit

/// The open playlist's artwork, with its pictures drawn or read once.
@MainActor
final class ArtworkCache {
    private(set) var artwork: PlaylistArtwork = .automatic
    /// The chosen artwork's picture; nil for the Lectern mark or automatic artwork.
    private(set) var chosenImage: UIImage?
    /// Folder covers by episode folder, for automatic artwork; nil where a folder has none.
    var covers: [URL: UIImage?] = [:]

    func reset(for artwork: PlaylistArtwork) {
        self.artwork = artwork
        chosenImage = ArtworkImages.image(for: artwork, folders: [])
        covers = [:]
    }
}
