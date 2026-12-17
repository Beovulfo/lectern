import PlayerCore
import SwiftUI

/// The circular 10-second arrow, no shape around it. Taps add up, and holding it keeps skipping:
/// the running total ("−30 s") shows above the arrow, cleared a moment after the last skip.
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
        // Held down, the button keeps skipping: 10, 20, 30 s and on, with the total above it.
        .buttonRepeatBehavior(.enabled)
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
