import SwiftUI

struct ProgressSlider: View {
    let player: AudioPlayer
    /// A note or bookmark in this chapter, drawn as a tick on the bar.
    struct Mark: Hashable {
        let position: Double
        let isBookmark: Bool
    }

    var marks: [Mark] = []
    @State private var scrubPosition: Double?

    var body: some View {
        VStack(spacing: 6) {
            ScrubBar(
                value: scrubPosition ?? player.currentTime,
                total: max(player.duration, 1),
                marks: marks,
                onScrub: { scrubPosition = $0 },
                onEnd: {
                    if let target = scrubPosition { player.seek(to: target) }
                    scrubPosition = nil
                }
            )
            // VoiceOver gets a standard adjustable slider.
            .accessibilityRepresentation {
                Slider(value: Binding(get: { player.currentTime }, set: { player.seek(to: $0) }),
                       in: 0...max(player.duration, 1)) { Text("Position") }
            }
            HStack {
                Text(Duration.seconds(scrubPosition ?? player.currentTime), format: .time(pattern: .minuteSecond))
                Spacer()
                if let left = player.sleepTimeLeft {
                    // Sleep timer countdown, centred between the elapsed and remaining times.
                    Label {
                        Text(player.sleepTimer == .endOfChapter
                             ? "End of chapter"
                             : Duration.seconds(left).formatted(.time(pattern: .minuteSecond)))
                    } icon: {
                        Image(systemName: "moon.zzz.fill")
                    }
                    .foregroundStyle(Theme.accent)
                    .accessibilityLabel("Sleep timer")
                    Spacer()
                }
                HStack(spacing: 0) {
                    Text(verbatim: "-")
                    Text(
                        Duration.seconds(max(player.duration - (scrubPosition ?? player.currentTime), 0)),
                        format: .time(pattern: .minuteSecond)
                    )
                }
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(Theme.inkSubtle)
        }
    }
}

/// A thin progress track with a small thumb; the system slider's thumb is too large for this screen.
private struct ScrubBar: View {
    let value: Double
    let total: Double
    var marks: [ProgressSlider.Mark] = []
    let onScrub: (Double) -> Void
    let onEnd: () -> Void
    @State private var isDragging = false

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let fraction = min(max(value / total, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track).frame(height: 4)
                Capsule().fill(Theme.accent).frame(width: width * fraction, height: 4)
                // Notes are quiet grey ticks; bookmarks stand out in the accent colour.
                ForEach(marks.sorted { !$0.isBookmark && $1.isBookmark }, id: \.self) { mark in
                    Capsule()
                        .fill(mark.isBookmark ? Theme.accent : Theme.inkSubtle)
                        .frame(width: 3, height: mark.isBookmark ? 14 : 10)
                        // A dark edge keeps the tick visible on the yellow, played part of the bar.
                        .overlay(Capsule().strokeBorder(Theme.canvas, lineWidth: 0.75))
                        .offset(x: width * min(max(mark.position / total, 0), 1) - 1.5)
                }
                Circle()
                    .fill(Theme.ink)
                    .frame(width: isDragging ? 20 : 14, height: isDragging ? 20 : 14)
                    .offset(x: width * fraction - (isDragging ? 10 : 7))
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        isDragging = true
                        onScrub(min(max(drag.location.x / width, 0), 1) * total)
                    }
                    .onEnded { _ in
                        isDragging = false
                        onEnd()
                    }
            )
            .animation(.easeOut(duration: 0.15), value: isDragging)
        }
        .frame(height: 28)
    }
}
