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
    /// The episode's chapters: the bar is split into one piece per chapter. Grab the dot (or the bar
    /// anywhere) and drag: playback goes exactly where you let go, and the chapter under the finger is
    /// named above it. Near a chapter's start the dot sticks to it, with a tick. Letting go well away
    /// from the bar changes nothing.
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
                    let start = Duration.seconds(scrubPosition ?? topics[index].start).formatted(.time(pattern: .minuteSecond))
                    return "\(index + 1) · \(topics[index].title) · \(start)"
                },
                onScrub: { scrubPosition = $0 },
                onEnd: { position in
                    if let position { player.seek(to: position) }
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

/// The progress bar: a thick track, a dot that is easy to grab, and a tall touch area (44 pt, the
/// iOS minimum) so the finger never misses it. The whole bar is the handle: touching anywhere on it
/// picks up the dot there.
private struct ScrubBar: View {
    let value: Double
    let total: Double
    var marks: [ProgressSlider.Mark] = []
    var topicStarts: [TimeInterval] = []
    /// Shown above the thumb while dragging.
    var label: String?
    let onScrub: (Double) -> Void
    /// Whether the finger was let go well away from the bar, which cancels.
    let onEnd: (Double?) -> Void
    @State private var isDragging = false
    /// The chapter start the dot is stuck to while dragging, for a tick each time it sticks.
    @State private var stuckTo: TimeInterval?

    static let height: CGFloat = 44
    static let track: CGFloat = 8
    private static let thumb: CGFloat = 20
    private static let thumbDragging: CGFloat = 30
    /// How close (in points) the finger must come to a chapter start for the dot to stick to it.
    private static let stickiness: CGFloat = 8

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let fraction = min(max(value / total, 0), 1)
            let thumb = isDragging ? Self.thumbDragging : Self.thumb
            ZStack(alignment: .leading) {
                if topicStarts.count > 1 {
                    TopicTrack(value: value, total: total, starts: topicStarts, width: width)
                } else {
                    Capsule().fill(Theme.track).frame(height: Self.track)
                    Capsule().fill(Theme.accent).frame(width: width * fraction, height: Self.track)
                }
                // Notes are quiet grey ticks on the bar.
                ForEach(marks.filter { !$0.isBookmark }, id: \.self) { mark in
                    Capsule()
                        .fill(Theme.inkSubtle)
                        .frame(width: 3, height: Self.track + 6)
                        .overlay(Capsule().strokeBorder(Theme.canvas, lineWidth: 0.75))
                        .offset(x: x(of: mark.position, width: width) - 1.5)
                }
                // Bookmarks stand out: a white line through the bar (it shows on the played part
                // too) under a small bookmark flag above it.
                ForEach(marks.filter(\.isBookmark), id: \.self) { mark in
                    VStack(spacing: 1) {
                        Image(systemName: "bookmark.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Theme.accent)
                        Capsule()
                            .fill(Theme.ink)
                            .frame(width: 3, height: Self.track + 8)
                            .overlay(Capsule().strokeBorder(Theme.canvas, lineWidth: 0.75))
                    }
                    .frame(width: 14)
                    .offset(x: x(of: mark.position, width: width) - 7, y: -7)
                    .accessibilityHidden(true)
                }
                Circle()
                    .fill(Theme.ink)
                    .overlay(Circle().strokeBorder(Theme.canvas.opacity(0.6), lineWidth: 1))
                    .shadow(color: .black.opacity(0.35), radius: isDragging ? 6 : 3, y: 1)
                    .frame(width: thumb, height: thumb)
                    .offset(x: width * fraction - thumb / 2)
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
                        .offset(x: min(max(width * fraction - 130, -60), width - 200), y: -38)
                        .transition(.opacity)
                        .accessibilityHidden(true)
                }
            }
            // Full width: the chapter pieces are placed by offset, which would leave the touch area one
            // piece wide, and a drag on the rest of the bar would go to the screen behind (swipe back).
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            // High priority, so a drag on the bar is never taken by the screen behind it.
            .highPriorityGesture(
                // A tiny move first, so a stray tap never moves playback; after that the dot
                // follows the finger anywhere along the bar.
                DragGesture(minimumDistance: 2, coordinateSpace: .local)
                    .onChanged { drag in
                        if !isDragging { isDragging = true }
                        let target = position(at: drag.location.x, width: width)
                        let stuck = topicStarts.contains(target) ? target : nil
                        if stuck != stuckTo { stuckTo = stuck }
                        onScrub(target)
                    }
                    .onEnded { drag in
                        isDragging = false
                        stuckTo = nil
                        let cancelled = abs(drag.location.y - proxy.size.height / 2) > 90
                        onEnd(cancelled ? nil : position(at: drag.location.x, width: width))
                    }
            )
            .sensoryFeedback(.impact(weight: .light), trigger: stuckTo) { _, new in new != nil }
            .sensoryFeedback(.impact(weight: .medium), trigger: isDragging) { _, new in new }
            .animation(.easeOut(duration: 0.15), value: isDragging)
        }
        .frame(height: Self.height)
    }

    private func position(at location: CGFloat, width: CGFloat) -> Double {
        let raw = min(max(location / max(width, 1), 0), 1) * total
        return TopicStudy.dragTarget(raw, pieceStarts: topicStarts.count > 1 ? topicStarts : [],
                                     tolerance: Double(Self.stickiness / max(width, 1)) * total)
    }

    private func x(of position: Double, width: CGFloat) -> CGFloat {
        width * min(max(position / total, 0), 1)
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
                let height: CGFloat = isCurrent ? ScrubBar.track + 4 : ScrubBar.track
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
