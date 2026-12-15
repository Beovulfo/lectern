import PlayerCore
import SwiftUI

/// The episode's real sound waves around the clip, with a handle for its start and one for its end.
///
/// - Each handle moves on its own, by how far the finger moved since it touched down.
/// - The stretch of episode on screen stays put while a handle moves; drag the waves
///   themselves to look earlier or later in the episode.
struct ClipTrimmer: View {
    @Binding var range: ClipRange
    let audio: URL

    /// Start of the stretch on screen: centred on the clip when the sheet opens, then it only
    /// moves when the waves are dragged, so handles never shift under the finger.
    @State private var windowStart: TimeInterval?
    /// The value the current drag started from: the handle's time, or the window's start.
    @State private var dragOrigin: TimeInterval?
    @State private var levels: [Int: [Float]] = [:]

    private static let height: CGFloat = 64

    /// 3 minutes on screen, or the whole episode when it's shorter.
    private var span: TimeInterval { min(ClipRange.maximumLength * 1.5, max(range.episodeLength, 1)) }

    private var lower: TimeInterval { clamp(windowStart ?? (range.start + range.end - span) / 2) }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let place = { (seconds: TimeInterval) in CGFloat((seconds - lower) / span) * width }
            let seconds = { (points: CGFloat) in TimeInterval(points / width) * span }

            ZStack(alignment: .leading) {
                waves(width: width, selected: false)
                    .gesture(DragGesture(minimumDistance: 4).onChanged { drag in
                        let origin = dragOrigin ?? lower
                        dragOrigin = origin
                        windowStart = clamp(origin - seconds(drag.translation.width))
                    }.onEnded { _ in dragOrigin = nil })
                waves(width: width, selected: true)
                    .mask(alignment: .leading) {
                        Rectangle()
                            .frame(width: max(place(range.end) - place(range.start), 0))
                            .offset(x: place(range.start))
                    }
                    .allowsHitTesting(false)
                handle(label: "Clip start", at: place(range.start)) { translation in
                    let origin = dragOrigin ?? range.start
                    dragOrigin = origin
                    range.setStart(origin + seconds(translation))
                } step: { range.setStart(range.start + $0) }
                handle(label: "Clip end", at: place(range.end)) { translation in
                    let origin = dragOrigin ?? range.end
                    dragOrigin = origin
                    range.setEnd(origin + seconds(translation))
                } step: { range.setEnd(range.end + $0) }
            }
            .frame(width: width, height: Self.height)
            .clipped()
        }
        .frame(height: Self.height)
        .sensoryFeedback(.selection, trigger: Int(range.length))
        .onAppear { windowStart = lower }
        .task(id: AudioLevels.chunk(for: lower)) { await loadLevels() }
    }

    private func clamp(_ start: TimeInterval) -> TimeInterval {
        min(max(start, 0), max(range.episodeLength - span, 0))
    }

    /// One bar every 5 points, as tall as the sound is loud at that moment.
    private func waves(width: CGFloat, selected: Bool) -> some View {
        let count = max(Int(width / 5), 1)
        return HStack(alignment: .center, spacing: 2) {
            ForEach(0..<count, id: \.self) { index in
                let time = lower + span * (Double(index) + 0.5) / Double(count)
                Capsule().frame(width: 3, height: 6 + 52 * CGFloat(level(at: time)))
            }
        }
        .frame(width: width, height: Self.height, alignment: .leading)
        .contentShape(Rectangle())
        .foregroundStyle(selected ? Theme.accent : Theme.track)
    }

    private func level(at time: TimeInterval) -> Float {
        let chunk = AudioLevels.chunk(for: time)
        guard let values = levels[chunk], !values.isEmpty else { return 0.15 }
        let index = Int((time - Double(chunk) * AudioLevels.chunkSeconds) * AudioLevels.perSecond)
        return values[min(max(index, 0), values.count - 1)]
    }

    /// Reads the chunks on screen that aren't loaded yet; a 3-minute window is 7 chunks of 30 s.
    private func loadLevels() async {
        let first = AudioLevels.chunk(for: lower)
        for chunk in first...AudioLevels.chunk(for: lower + span) where levels[chunk] == nil {
            let values = await AudioLevels.load(url: audio, chunk: chunk)
            if Task.isCancelled { return }
            levels[chunk] = values
        }
    }

    private func handle(label: String, at offset: CGFloat, drag: @escaping (CGFloat) -> Void,
                        step: @escaping (TimeInterval) -> Void) -> some View {
        Capsule()
            .fill(Theme.ink)
            .frame(width: 6, height: 60)
            .shadow(color: .black.opacity(0.4), radius: 3)
            .frame(width: 44, height: Self.height)  // a full finger's width to grab
            .contentShape(Rectangle())
            .position(x: offset, y: Self.height / 2)
            .highPriorityGesture(DragGesture(minimumDistance: 0)
                .onChanged { drag($0.translation.width) }
                .onEnded { _ in dragOrigin = nil })
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAdjustableAction { step($0 == .increment ? 1 : -1) }
    }
}
