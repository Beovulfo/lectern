import AVKit
import SwiftUI

/// The system AirPlay picker: sends audio to a HomePod, Apple TV, AirPlay speaker or Bluetooth device.
struct AirPlayButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        AVRoutePickerView()
    }

    /// Runs again when the theme changes, so the colours follow it.
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {
        uiView.tintColor = UIColor(Theme.inkMuted)
        uiView.activeTintColor = UIColor(Theme.accent)
    }
}
