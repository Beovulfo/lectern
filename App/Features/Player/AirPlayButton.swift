import AVKit
import SwiftUI

/// The system AirPlay picker: sends audio to a HomePod, Apple TV, AirPlay speaker or Bluetooth device.
struct AirPlayButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.tintColor = UIColor(Theme.inkMuted)
        picker.activeTintColor = UIColor(Theme.accent)
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
