import Observation
import SwiftUI

/// A colour palette for the whole app. All are dark, with hairline panels and one accent.
struct Palette: Identifiable, Equatable {
    let id: String
    let name: String
    let canvas: Color
    let glow: Color
    let panel: Color
    let hairline: Color
    let track: Color
    let accent: Color
    /// The palette's brand colours, used for the player's artwork tile and transcript card:
    /// `deep` to `deepEnd` is the tile's gradient, `signal` fills the logo's bars.
    let deep: Color
    let deepEnd: Color
    let signal: Color

    /// Navy-black with Senyera yellow. The default.
    static let midnight = Palette(
        id: "midnight", name: "Midnight",
        canvas: Color(hex: 0x05070D), glow: Color(hex: 0x0D1A3A),
        panel: Color(hex: 0x0C111C), hairline: Color(hex: 0x232B3D),
        track: Color(hex: 0x1A2132), accent: Color(hex: 0xFCDD09),
        deep: Color(hex: 0x0B4FB8), deepEnd: Color(hex: 0x002560), signal: Color(hex: 0xE4232B)
    )

    /// True black for OLED screens, with a soft white accent.
    static let black = Palette(
        id: "black", name: "Black",
        canvas: .black, glow: Color(hex: 0x111318),
        panel: Color(hex: 0x0B0C0F), hairline: Color(hex: 0x24262C),
        track: Color(hex: 0x1C1E23), accent: Color(hex: 0xF3F5F9),
        deep: Color(hex: 0x3A3E48), deepEnd: Color(hex: 0x111318), signal: Color(hex: 0x6B7180)
    )

    /// Deep Mediterranean blue with a warm red accent.
    static let sea = Palette(
        id: "sea", name: "Mediterranean",
        canvas: Color(hex: 0x020B1F), glow: Color(hex: 0x0B3A8C),
        panel: Color(hex: 0x081733), hairline: Color(hex: 0x1C3260),
        track: Color(hex: 0x142748), accent: Color(hex: 0xFF4A52),
        deep: Color(hex: 0x1A5FD6), deepEnd: Color(hex: 0x062A6B), signal: Color(hex: 0xFCDD09)
    )

    /// Dark green with a soft mint accent, easy on the eyes at night.
    static let forest = Palette(
        id: "forest", name: "Forest",
        canvas: Color(hex: 0x040A08), glow: Color(hex: 0x0E2A20),
        panel: Color(hex: 0x0A1511), hairline: Color(hex: 0x1F3329),
        track: Color(hex: 0x15241D), accent: Color(hex: 0x7BE0A6),
        deep: Color(hex: 0x1F6B4A), deepEnd: Color(hex: 0x0A2A1E), signal: Color(hex: 0x2E9E6A)
    )

    static let all: [Palette] = [.midnight, .black, .sea, .forest]

    static let storageKey = "palette"
}

/// The chosen palette, saved on the phone. Views that read `Theme` colours redraw when it changes.
@MainActor
@Observable
final class PaletteStore {
    static let shared = PaletteStore()

    var palette: Palette {
        didSet { UserDefaults.standard.set(palette.id, forKey: Palette.storageKey) }
    }

    private init() {
        let id = UserDefaults.standard.string(forKey: Palette.storageKey)
        palette = Palette.all.first { $0.id == id } ?? .midnight
    }
}

/// Alternate home screen icons. `nil` is the main icon.
struct AppIconOption: Identifiable {
    let id: String
    let name: String
    let iconName: String?

    var preview: String { "IconPreview-\(id)" }

    static let all: [AppIconOption] = [
        AppIconOption(id: "Lectern", name: "Lectern", iconName: nil),
        AppIconOption(id: "Midnight", name: "Midnight", iconName: "AppIcon-Midnight"),
        AppIconOption(id: "Senyera", name: "Senyera", iconName: "AppIcon-Senyera"),
        AppIconOption(id: "Mono", name: "Mono", iconName: "AppIcon-Mono")
    ]
}
