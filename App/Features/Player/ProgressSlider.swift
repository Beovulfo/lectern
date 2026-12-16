import PlayerCore
import SwiftUI

struct ProgressSlider: View {
    let player: AudioPlayer
    /// A note or bookmark in this chapter, drawn as a tick on the bar.
    struct Mark: Hashable {
        let position: Double
        let isBookmark: Bool
    }

    var marks: [Mark] = []
    /// The episode's topics: the bar is split into one piece per topic. Tap a piece to jump to the
    /// start of its topic; while dragging, the topic's name floats above the thumb.
    var topics: [EpisodeMarker] = []
    @State private var scrubPosition: Double?

    /// Where each piece of the bar starts: 0, then each topic (a piece before the first topic, if
    /// it starts later); empty without topics.
    private var topicStarts: [TimeInterval] {
        guard topics.count > 1, let first = topics.first else { return [] }
        return (first.start > 0.5 ? [0] : []) + topics.map(\.start)
    }

    /// The topic under the thumb while dragging.
    private var scrubbedTopic: Int? {
        guard topics.count > 1, let scrubPosition else { return nil }
        return EpisodeMarkers.current(in: topics, at: scrubPosition)
    }

    var body: some View {
        VStack(spacing: 6) {
            ScrubBar(
                value: scrubPosition ?? player.currentTime,
                total: max(player.duration, 1),
                marks: marks,
                topicStarts: topicStarts,
                label: scrubbedTopic.map { "\($0 + 1) · \(topics[$0].title)" },
                onScrub: { scrubPosition = $0 },
                onEnd: { isTap in
                    if var target = scrubPosition {
                        // A tap on a topic's piece starts that topic; a drag goes exactly where it ends.
                        if isTap, topicStarts.count > 1 {
                            target = topicStarts.last { $0 <= target + 0.25 } ?? 0
                        }
                        player.seek(to: target)
                    }
                    scrubPosition = nil
                }
            )
            .sensoryFeedback(.selection, trigger: scrubbedTopic)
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
    var topicStarts: [TimeInterval] = []
    /// Shown above the thumb while dragging.
    var label: String?
    let onScrub: (Double) -> Void
    /// Whether it was a tap rather than a drag.
    let onEnd: (_ isTap: Bool) -> Void
    @State private var isDragging = false

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let fraction = min(max(value / total, 0), 1)
            ZStack(alignment: .leading) {
                if topicStarts.count > 1 {
                    TopicTrack(value: value, total: total, starts: topicStarts, width: width)
                } else {
                    Capsule().fill(Theme.track).frame(height: 4)
                    Capsule().fill(Theme.accent).frame(width: width * fraction, height: 4)
                }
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
                if isDragging, let label {
                    Text(label)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.canvas)
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Theme.accent))
                        .fixedSize()
                        .frame(width: 220)
                        .offset(x: min(max(width * fraction - 110, -40), width - 180), y: -32)
                        .transition(.opacity)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        isDragging = true
                        onScrub(min(max(drag.location.x / width, 0), 1) * total)
                    }
                    .onEnded { drag in
                        isDragging = false
                        onEnd(abs(drag.translation.width) < 4 && abs(drag.translation.height) < 4)
                    }
            )
            .animation(.easeOut(duration: 0.15), value: isDragging)
        }
        .frame(height: 28)
    }
}

/// The bar as a map of the episode's topics: one piece per topic with a small gap between them.
/// Topics already heard are filled; the one playing is a little taller and fills as it plays.
private struct TopicTrack: View {
    let value: Double
    let total: Double
    let starts: [TimeInterval]
    let width: CGFloat

    private static let gap: CGFloat = 3

    var body: some View {
        ZStack(alignment: .leading) {
            ForEach(starts.indices, id: \.self) { index in
                let start = starts[index]
                let end = index + 1 < starts.count ? starts[index + 1] : total
                let left = width * min(max(start / total, 0), 1)
                let right = width * min(max(end / total, 0), 1)
                let pieceWidth = max(right - left - (index + 1 < starts.count ? Self.gap : 0), 1)
                let filled = pieceWidth * min(max((value - start) / max(end - start, 0.001), 0), 1)
                let isCurrent = value >= start && value < end
                let height: CGFloat = isCurrent ? 6 : 4
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    Capsule().fill(Theme.accent.opacity(isCurrent ? 1 : 0.75)).frame(width: filled)
                }
                .frame(width: pieceWidth, height: height)
                .offset(x: left)
            }
        }
        .animation(.easeOut(duration: 0.2), value: currentIndex)
    }

    private var currentIndex: Int { starts.lastIndex { $0 <= value } ?? 0 }
}
