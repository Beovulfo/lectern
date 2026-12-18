import Foundation
import PlayerCore
import UIKit

extension AudioPlayer {
    /// Artwork chosen in the player: shown at once, and on the lock screen.
    func changeArtwork(_ artwork: PlaylistArtwork) {
        artworkCache.reset(for: artwork)
        artworkVersion += 1
    }

    /// A chapter's artwork picture, or nil for the Lectern mark. With automatic artwork it is the
    /// cover in the episode's own folder (a subfolder), else in the folder of the source it comes
    /// from: in a combined playlist that is its own show, never another show's cover.
    func artworkImage(for chapter: LoadedChapter) -> UIImage? {
        _ = artworkVersion
        guard case .automatic = artworkCache.artwork else { return artworkCache.chosenImage }
        let episodeFolder = chapter.url.deletingLastPathComponent()
        if let cached = artworkCache.covers[episodeFolder] { return cached }
        var folders = [episodeFolder]
        if let source = openFolders?.location(ofChapterID: chapter.id)?.folder ?? folderURL,
           source.standardizedFileURL != episodeFolder.standardizedFileURL {
            folders.append(source)
        }
        let image = ArtworkImages.image(for: .automatic, folders: folders)
        artworkCache.covers[episodeFolder] = image
        return image
    }
}
