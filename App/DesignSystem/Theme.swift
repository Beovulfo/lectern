import SwiftUI

/// Lectern's style: dark canvas, hairline panels, one accent. "Midnight" is the default palette.
/// The tokens are documented in `Design/DESIGN.md`; change them there and here together.
@MainActor
enum Theme {
    /// The palette chosen in Appearance. Reading it inside a view's body subscribes that view to changes.
    static var palette: Palette { PaletteStore.shared.palette }

    // Surfaces
    static var canvas: Color { palette.canvas }
    static var glow: Color { palette.glow }
    static var panel: Color { palette.panel }
    static var hairline: Color { palette.hairline }
    static var track: Color { palette.track }

    // Text
    static let ink = Color(hex: 0xF3F5F9)
    static let inkMuted = Color(hex: 0xD0D6E0)
    static let inkSubtle = Color(hex: 0x8A93A6)

    // The only accent: progress, focus and the selected item.
    static var accent: Color { palette.accent }

    // Brand colours of the chosen palette (Midnight: the logo's blue, red and yellow).
    static var deep: Color { palette.deep }
    static var deepEnd: Color { palette.deepEnd }
    static var signal: Color { palette.signal }

    /// Canvas with a soft navy glow at the top, behind every screen.
    static var background: some View {
        RadialGradient(
            colors: [glow, canvas],
            center: .top,
            startRadius: 0,
            endRadius: 520
        )
        .ignoresSafeArea()
    }

    enum Radius {
        static let control: CGFloat = 10
        static let artwork: CGFloat = 16
    }
}

extension Color {
    /// A colour from a 0xRRGGBB literal.
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// A square hairline-outlined panel button, used for the skip controls.
struct PanelButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(Theme.inkMuted)
            .frame(width: 46, height: 46)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .fill(configuration.isPressed ? Theme.hairline : Theme.panel)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )
    }
}

/// The big round play/pause button: light ink circle, dark glyph.
struct PlayButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 28, weight: .semibold))
            .foregroundStyle(Theme.canvas)
            .frame(width: 72, height: 72)
            .background(Circle().fill(Theme.ink))
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
