import SwiftUI

/// Lectern's "Midnight" style: navy-black canvas, hairline panels, one yellow accent.
/// The tokens are documented in `Design/DESIGN.md`; change them there and here together.
enum Theme {
    // Surfaces
    static let canvas = Color(hex: 0x05070D)
    static let glow = Color(hex: 0x0D1A3A)
    static let panel = Color(hex: 0x0C111C)
    static let hairline = Color(hex: 0x232B3D)
    static let track = Color(hex: 0x1A2132)

    // Text
    static let ink = Color(hex: 0xF3F5F9)
    static let inkMuted = Color(hex: 0xD0D6E0)
    static let inkSubtle = Color(hex: 0x8A93A6)

    // The only accent: Senyera yellow. Progress, focus and the selected item.
    static let accent = Color(hex: 0xFCDD09)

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
