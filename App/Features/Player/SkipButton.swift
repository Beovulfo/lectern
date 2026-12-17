import PlayerCore
import SwiftUI

/// The circular 10-second arrow, no shape around it. Taps add up: a quick run of taps shows
/// the total ("−30 s") above the arrow, cleared a moment after the last tap.
struct SkipButton: View {
    let interval: SkipInterval

    @Environment(AudioPlayer.self) private var player
    @State private var total: TimeInterval = 0
    @State private var reset: Task<Void, Never>?

    var body: some View {
        Button {
            player.skip(interval)
            add()
        } label: {
            Image(systemName: interval.systemImage)
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(Theme.ink)
                .frame(width: 56, height: 56)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) {
            if abs(total) > abs(interval.seconds) {
                Text(total < 0 ? "−\(Int(-total)) s" : "+\(Int(total)) s")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.accent)
                    .fixedSize()
                    .offset(y: -18)
                    .transition(.opacity)
                    .accessibilityHidden(true)
            }
        }
        .animation(.easeOut(duration: 0.2), value: total)
        .help(interval.label)
        .accessibilityLabel(interval.label)
    }

    private func add() {
        total += interval.seconds
        reset?.cancel()
        reset = Task {
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            total = 0
        }
    }
}
