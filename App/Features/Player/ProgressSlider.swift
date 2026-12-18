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
    /// The episode's topics: the bar is split into one piece per topic. Touch the bar and slide
    /// along it to browse: the topic under the finger is named above it, with a tick at each topic.
    /// Letting go in another topic starts it; letting go in the topic playing, or well away from the
    /// bar, changes nothing. A touch must move a little before browsing starts.
    var topics: [EpisodeMarker] = []
    @State private var scrubPosition: Double?

    /// Where each piece of the bar starts: 0, then each topic (a piece before the first topic, if
    /// it starts later); empty without topics.
    private var topicStarts: [TimeInterval] {
        guard topics.count > 1, let first = topics.first else { return [] }
        return (first.start > 0.5 ? [0] : []) + topics.map(\.start)
    }

    /// The topic playing, with topics; hidden while browsing (the label above the bar names it).
    private var playingTopic: Int? {
        guard topics.count > 1, scrubPosition == nil else { return nil }
        return EpisodeMarkers.current(in: topics, at: player.currentTime)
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
                label: scrubbedTopic.map { index in
                    let start = Duration.seconds(topics[index].start).formatted(.time(pattern: .minuteSecond))
                    return "\(index + 1) · \(topics[index].title) · \(start)"
                },
                onScrub: { scrubPosition = $0 },
                onEnd: { cancelled in
                    if !cancelled, let position = scrubPosition {
                        if topicStarts.count > 1 {
                            if let start = TopicStudy.releaseTarget(playingAt: player.currentTime, releasedAt: position,
                                                                    pieceStarts: topicStarts) {
                                player.seek(to: start)
                            }
                        } else {
                            player.seek(to: position)
                        }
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
                             ? "End of episode"
                             : Duration.seconds(left).formatted(.time(pattern: .minuteSecond)))
                    } icon: {
                        Image(systemName: "moon.zzz.fill")
                    }
                    .foregroundStyle(Theme.accent)
                    .accessibilityLabel("Sleep timer")
                    Spacer()
                } else if let topic = playingTopic {
                    // The topic playing, so the split bar reads as topics.
                    Text("Chapter \(topic + 1) · \(topics[topic].title)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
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
    /// Whether the finger was let go well away from the bar, which cancels.
    let onEnd: (_ cancelled: Bool) -> Void
    @State private var isDragging = false

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let fraction = min(max(value / total, 0), 1)
            ZStack(alignment: .leading) {
                if topicStarts.count > 1 {
                    TopicTrack(value: value, total: total, starts: topicStarts, width: width)
                } else {
                    Capsule().fill(Theme.track).frame(height: 6)
                    Capsule().fill(Theme.accent).frame(width: width * fraction, height: 6)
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
                        .frame(width: 260)
                        .offset(x: min(max(width * fraction - 130, -60), width - 200), y: -32)
                        .transition(.opacity)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                // With topics a stray touch does nothing: browsing starts after a small move.
                DragGesture(minimumDistance: topicStarts.count > 1 ? 8 : 0)
                    .onChanged { drag in
                        isDragging = true
                        onScrub(min(max(drag.location.x / width, 0), 1) * total)
                    }
                    .onEnded { drag in
                        isDragging = false
                        onEnd(abs(drag.location.y - proxy.size.height / 2) > 70)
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

    private static let gap: CGFloat = 4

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
                let height: CGFloat = isCurrent ? 9 : 7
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
