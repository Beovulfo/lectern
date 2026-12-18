import SwiftUI
import UIKit

/// Turns a playlist's artwork into a picture, for the lock screen and the player.
@MainActor
enum ArtworkImages {
    /// Built-in designs drawn once, then kept.
    private static var presets: [String: UIImage] = [:]

    /// The picture for an episode, or nil for the Lectern mark. `folders` are where to look for a
    /// cover with automatic artwork: the episode's own folder first, then its show's folder.
    static func image(for artwork: PlaylistArtwork, folders: [URL]) -> UIImage? {
        switch artwork {
        case .automatic: return folders.lazy.compactMap(cover(in:)).first
        case .lectern: return nil
        case .photo(let data): return UIImage(data: data)
        case .preset(let preset): return image(for: preset)
        }
    }

    static func image(for preset: ArtworkPreset) -> UIImage? {
        if let drawn = presets[preset.id] { return drawn }
        let renderer = ImageRenderer(content: ArtworkPresetView(preset: preset, cornerRadius: 0)
            .frame(width: 600, height: 600))
        renderer.scale = 1
        let drawn = renderer.uiImage
        presets[preset.id] = drawn
        return drawn
    }

    /// A cover.jpg, cover.png, folder.jpg or folder.png in the folder, any letter case.
    static func cover(in folder: URL) -> UIImage? {
        let names: Set = ["cover.jpg", "cover.jpeg", "cover.png", "folder.jpg", "folder.jpeg", "folder.png"]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.first { names.contains($0.lastPathComponent.lowercased()) }
            .flatMap { UIImage(contentsOfFile: $0.path) }
    }

    /// A picture from Photos made small enough to keep with the playlist: a square JPEG of 600 pixels.
    static func thumbnail(from data: Data) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let side: CGFloat = 600
        let scale = max(side / image.size.width, side / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let square = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            image.draw(in: CGRect(x: (side - size.width) / 2, y: (side - size.height) / 2,
                                  width: size.width, height: size.height))
        }
        return square.jpegData(compressionQuality: 0.85)
    }
}

/// A built-in artwork: the preset's symbol on its gradient.
struct ArtworkPresetView: View {
    let preset: ArtworkPreset
    var cornerRadius: CGFloat = 14

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: preset.top), Color(hex: preset.bottom)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay {
                    Group {
                        if let glyph = preset.glyph {
                            Text(verbatim: glyph)
                                .font(.system(size: side * 0.5, weight: .bold, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                                .padding(.horizontal, side * 0.08)
                        } else {
                            Image(systemName: preset.symbol)
                                .font(.system(size: side * 0.42, weight: .semibold))
                        }
                    }
                    .foregroundStyle(.white.opacity(0.92))
                    .shadow(color: .black.opacity(0.25), radius: side * 0.03, y: side * 0.015)
                }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityLabel(preset.name)
    }
}

/// A playlist's artwork as a rounded tile: the picture when there is one, else the Lectern mark.
struct PlaylistArtworkTile: View {
    let image: UIImage?
    var cornerRadius: CGFloat = 14

    var body: some View {
        if let image {
            // A clear square sized by its container, so a picture that isn't square is cropped to fit.
            Color.clear
                .overlay {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(.white.opacity(0.08)))
                .accessibilityHidden(true)
        } else {
            BrandTile(cornerRadius: cornerRadius)
        }
    }
}

/// Small artwork for the library's cards, read once per playlist and kept while Lectern runs.
/// The same source as the player: the chosen artwork, else the first cover in the playlist's
/// folders, else the Lectern mark.
@MainActor
enum LibraryArtwork {
    private static var thumbnails: [String: UIImage?] = [:]

    /// What the card shows changes when the artwork, the folders or the episodes change.
    static func key(for playlist: PlaylistRecord) -> String {
        [playlist.artworkStyle, "\(playlist.artworkPhoto?.count ?? 0)", "\(playlist.sourceKeys.count)",
         "\(playlist.chapterCount)", "\(playlist.bookmarkData.hashValue)"].joined(separator: "|")
    }

    static func cached(for playlist: PlaylistRecord) -> UIImage?? {
        thumbnails[key(for: playlist)]
    }

    static func thumbnail(for playlist: PlaylistRecord) -> UIImage? {
        let key = key(for: playlist)
        if let cached = thumbnails[key] { return cached }
        let image: UIImage?
        if case .automatic = playlist.artwork {
            if let folders = try? playlist.openFolders() {
                image = folders.sources.lazy.compactMap { ArtworkImages.cover(in: $0.folder) }.first
                folders.stopAccessing()
            } else {
                image = nil
            }
        } else {
            image = ArtworkImages.image(for: playlist.artwork, folders: [])
        }
        let small = image.map { $0.preparingThumbnail(of: CGSize(width: 144, height: 144)) ?? $0 }
        thumbnails[key] = small
        return small
    }
}

/// A playlist's artwork on its library card: drawn from the cache at once, read after the first frame.
struct LibraryArtworkTile: View {
    let playlist: PlaylistRecord
    @State private var image: UIImage?
    @State private var isLoaded = false

    var body: some View {
        Group {
            if isLoaded {
                PlaylistArtworkTile(image: image, cornerRadius: 10)
            } else {
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.track)
            }
        }
        .frame(width: 52, height: 52)
        .accessibilityHidden(true)
        .task(id: LibraryArtwork.key(for: playlist)) {
            if let cached = LibraryArtwork.cached(for: playlist) {
                image = cached
            } else {
                // Lets the list appear first; reading a folder in iCloud Drive can take a moment.
                await Task.yield()
                image = LibraryArtwork.thumbnail(for: playlist)
            }
            isLoaded = true
        }
    }
}
