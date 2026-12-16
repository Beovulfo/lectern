import PlayerCore
import SwiftUI

/// The topic playing now, under the transcript: "2/5 · Blocked vs interleaved · 1:12 left",
/// with Replay topic and Next topic. Tap the title for every topic of the episode.
/// Its own view: it follows the time, and the rest of the player should not redraw with it.
struct TopicNowRow: View {
    let onShowTopics: () -> Void
    @Environment(AudioPlayer.self) private var player

    var body: some View {
        let topics = player.markers
        let position = TopicNavigation.position(in: topics, at: player.currentTime, duration: player.duration)
        HStack(spacing: 10) {
            Button(action: onShowTopics) {
                HStack(spacing: 10) {
                    Text(position.map { "\($0.index + 1)/\(topics.count)" } ?? "–/\(topics.count)")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(Theme.canvas)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.accent))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(position.map { topics[$0.index].title } ?? "Before the first topic")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                        if let position, player.duration > 0 {
                            let left = Duration.seconds(position.timeLeft(at: player.currentTime))
                                .formatted(.time(pattern: .minuteSecond))
                            Text("\(left) left in this topic")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(Theme.inkSubtle)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel(position.map { "Topic \($0.index + 1) of \(topics.count), \(topics[$0.index].title)" }
                                ?? "Topics")
            .accessibilityHint("Shows every topic in this episode")

            topicButton("Replay topic", systemImage: "arrow.counterclockwise") { player.replayTopic() }
            topicButton("Next topic", systemImage: "chevron.forward.2") { player.nextTopic() }
                .disabled(TopicNavigation.nextTarget(in: topics, at: player.currentTime) == nil)
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.panel)
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.hairline))
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .animation(.easeOut(duration: 0.2), value: position?.index)
    }

    private func topicButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(title, systemImage: systemImage, action: action)
            .labelStyle(.iconOnly)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.inkMuted)
            .frame(width: 36, height: 36)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Theme.hairline))
            .contentShape(Rectangle())
    }
}

extension AudioPlayer {
    /// Back to the start of the topic playing (or the one before, in its first seconds).
    func replayTopic() {
        seek(to: TopicNavigation.replayTarget(in: markers, at: currentTime))
    }

    /// On to the next topic in this episode, if there is one.
    func nextTopic() {
        if let target = TopicNavigation.nextTarget(in: markers, at: currentTime) { seek(to: target) }
    }

    /// Where each topic starts, from 0, for the pieces of the progress bar; empty without topics.
    var topicStarts: [TimeInterval] {
        guard let first = markers.first else { return [] }
        return (first.start > 0.5 ? [0] : []) + markers.map(\.start)
    }
}
