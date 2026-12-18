import Foundation

/// What a playlist shows as its artwork: on the lock screen, in Control Center and in the player.
enum PlaylistArtwork: Equatable {
    /// The `cover.jpg` or `folder.png` in the episode's folder or its show's folder, else the Lectern mark.
    case automatic
    /// The Lectern mark, even when the folder has a cover.
    case lectern
    /// One of the built-in designs.
    case preset(ArtworkPreset)
    /// A picture chosen from Photos, saved with the playlist.
    case photo(Data)
}

/// A built-in artwork: a symbol, or a digit, on a two-colour gradient, drawn in code so it adds
/// nothing to the app's size.
struct ArtworkPreset: Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let symbol: String
    let top: UInt32
    let bottom: UInt32
    /// Drawn instead of the symbol: a digit ("7").
    var glyph: String?

    /// Ten colours, one per digit.
    private static let numberColours: [(top: UInt32, bottom: UInt32)] = [
        (0x5C677D, 0x1B2130), (0x1A5FD6, 0x062A6B), (0xE4232B, 0x5C0A0E), (0x2E9E6A, 0x0A2A1E),
        (0xF2B705, 0x8A4B00), (0x9B5DE5, 0x3A1468), (0x13A8B8, 0x05454D), (0xFF6B4A, 0x7A1E12),
        (0xE4508F, 0x5A1236), (0xA0673A, 0x3A1E0B),
    ]

    /// 0 to 9, for numbered courses.
    static let digits: [ArtworkPreset] = (0...9).map { digit in
        let colour = numberColours[digit]
        return ArtworkPreset(id: "number-\(digit)", name: "\(digit)", symbol: "number", top: colour.top,
                             bottom: colour.bottom, glyph: "\(digit)")
    }

    static let all: [ArtworkPreset] = [
        .init(id: "study", name: "Study", symbol: "books.vertical.fill", top: 0x1A5FD6, bottom: 0x062A6B),
        .init(id: "science", name: "Science", symbol: "atom", top: 0x2E9E6A, bottom: 0x0A2A1E),
        .init(id: "ideas", name: "Ideas", symbol: "lightbulb.max.fill", top: 0xF2B705, bottom: 0x8A4B00),
        .init(id: "mind", name: "Mind", symbol: "brain.head.profile.fill", top: 0x9B5DE5, bottom: 0x3A1468),
        .init(id: "languages", name: "Languages", symbol: "character.bubble.fill", top: 0xFF6B4A, bottom: 0x7A1E12),
        .init(id: "history", name: "History", symbol: "building.columns.fill", top: 0xB08968, bottom: 0x4A3220),
        .init(id: "maths", name: "Maths", symbol: "function", top: 0x4361EE, bottom: 0x14215E),
        .init(id: "code", name: "Code", symbol: "chevron.left.forwardslash.chevron.right", top: 0x4A5568, bottom: 0x111318),
        .init(id: "world", name: "World", symbol: "globe.europe.africa.fill", top: 0x13A8B8, bottom: 0x05454D),
        .init(id: "health", name: "Health", symbol: "heart.fill", top: 0xE4232B, bottom: 0x5C0A0E),
        .init(id: "business", name: "Business", symbol: "chart.line.uptrend.xyaxis", top: 0x3FA34D, bottom: 0x12331A),
        .init(id: "talks", name: "Talks", symbol: "waveform", top: 0xE4508F, bottom: 0x5A1236),
    ] + digits
}

extension PlaylistRecord {
    /// The artwork chosen in Edit. Stored as `artworkStyle` ("" automatic, "lectern", "photo",
    /// or "preset:<id>") with the picture in `artworkPhoto`.
    var artwork: PlaylistArtwork {
        get {
            switch artworkStyle {
            case "lectern": return .lectern
            case "photo": return artworkPhoto.map(PlaylistArtwork.photo) ?? .automatic
            default:
                if artworkStyle.hasPrefix("preset:"),
                   let preset = ArtworkPreset.all.first(where: { "preset:\($0.id)" == artworkStyle }) {
                    return .preset(preset)
                }
                return .automatic
            }
        }
        set {
            switch newValue {
            case .automatic:
                artworkStyle = ""
            case .lectern:
                artworkStyle = "lectern"
            case .preset(let preset):
                artworkStyle = "preset:\(preset.id)"
            case .photo:
                artworkStyle = "photo"
            }
            if case .photo(let data) = newValue {
                artworkPhoto = data
            } else {
                artworkPhoto = nil
            }
        }
    }
}
