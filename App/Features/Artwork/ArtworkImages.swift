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
                    Image(systemName: preset.symbol)
                        .font(.system(size: side * 0.42, weight: .semibold))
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

    var body: some View {
        if let image {
            // A clear square sized by its container, so a picture that isn't square is cropped to fit.
            Color.clear
                .overlay {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.08)))
                .accessibilityHidden(true)
        } else {
            BrandTile()
        }
    }
}
