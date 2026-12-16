import PlayerCore
import SwiftUI

/// The whole transcript as a page that follows the voice: the line being spoken is bright and marked
/// with the accent, the rest dimmed. Scroll to read ahead or back; **Now** returns to the voice.
/// Tap any line to play from its start.
struct TranscriptLinesView: View {
    let cues: [TranscriptCue]
    let time: TimeInterval
    /// Opens "Topics with your AI"; offered in the header while the episode has no topics.
    var onMakeTopics: (() -> Void)?
    @Environment(AudioPlayer.self) private var player
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Off while the person scrolls the transcript themselves, so it doesn't pull away from what they read.
    @State private var following = true

    /// Where the current line sits in the card: a little above the middle, so more of what comes next shows.
    private static let anchor = UnitPoint(x: 0.5, y: 0.38)

    var body: some View {
        let index = TranscriptBuilder.index(in: cues, at: time)
        let headings = topicHeadings
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("Transcript", systemImage: "captions.bubble.fill")
                    .foregroundStyle(Theme.accent)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if player.markers.isEmpty, following, let onMakeTopics {
                    Button("Add topics", systemImage: "sparkles", action: onMakeTopics)
                        .foregroundStyle(Theme.inkMuted)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().strokeBorder(Theme.hairline))
                        .accessibilityHint("Split this episode into topics with your AI")
                }
                if !following {
                    Button("Now", systemImage: "arrow.uturn.down") { following = true }
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Theme.hairline))
                        .accessibilityLabel("Back to what's playing")
                        .transition(.opacity)
                }
            }
            .font(.caption.weight(.semibold))
            .frame(height: 26)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(cues.indices, id: \.self) { line in
                            // With topics, each one starts with its heading, like a chapter in a book.
                            if let topic = headings[line] { heading(topic) }
                            row(line, isCurrent: line == index).id(line)
                        }
                    }
                    .padding(.vertical, 60)
                }
                .scrollIndicators(.hidden)
                // The lines fade out at the card's edges instead of being cut.
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.12),
                                             .init(color: .black, location: 0.86), .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .onScrollPhaseChange { _, phase in
                    if phase == .interacting { following = false }
                }
                .onChange(of: index, initial: true) { _, line in
                    guard following, let line else { return }
                    scroll(proxy, to: line)
                }
                .onChange(of: following) {
                    guard following, let index else { return }
                    scroll(proxy, to: index)
                }
            }
        }
        .animation(.easeOut(duration: 0.2), value: following)
    }

    /// The topic that starts at each line, by line index: the first line at or after the topic's start.
    private var topicHeadings: [Int: Int] {
        var headings: [Int: Int] = [:]
        for (topic, marker) in player.markers.enumerated() {
            if let line = cues.firstIndex(where: { $0.end > marker.start + 0.5 }), headings[line] == nil {
                headings[line] = topic
            }
        }
        return headings
    }

    private func heading(_ topic: Int) -> some View {
        let marker = player.markers[topic]
        return HStack(spacing: 8) {
            Text("\(topic + 1) · \(marker.title)")
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(topic == player.currentTopic ? Theme.accent : Theme.inkSubtle)
                .lineLimit(2)
            Rectangle().fill(Theme.hairline).frame(height: 1)
        }
        .padding(.top, topic == 0 ? 0 : 10)
        .contentShape(Rectangle())
        .onTapGesture {
            following = true
            player.seek(to: marker.start)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits([.isHeader, .isButton])
        .accessibilityHint("Plays this topic from its start")
    }

    private func row(_ line: Int, isCurrent: Bool) -> some View {
        let cue = cues[line]
        return HStack(alignment: .top, spacing: 10) {
            // Every line keeps the marker's room, so lines don't shift when the voice moves on.
            Capsule()
                .fill(isCurrent ? Theme.accent : .clear)
                .frame(width: 3)
            Text(cue.text)
                .font(.title3.weight(isCurrent ? .semibold : .regular))
                .fontDesign(.serif)
                .foregroundStyle(isCurrent ? Theme.ink : Theme.inkSubtle.opacity(0.75))
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            following = true
            player.seek(to: cue.start)
        }
        .animation(.easeInOut(duration: 0.25), value: isCurrent)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isCurrent ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint("Plays from this line")
    }

    private func scroll(_ proxy: ScrollViewProxy, to line: Int) {
        if reduceMotion {
            proxy.scrollTo(line, anchor: Self.anchor)
        } else {
            withAnimation(.easeInOut(duration: 0.45)) { proxy.scrollTo(line, anchor: Self.anchor) }
        }
    }
}
