import PlayerCore
import SwiftUI

/// One chapter in the chapter list: tap the circle to mark it, tap the title to play it, tap the
/// flag to flag it for review (also: swipe right to mark, swipe left to flag, or touch and hold).
struct ChapterRow: View {
    let title: String
    let status: ChapterStatus
    let isCurrent: Bool
    let isFlagged: Bool
    let length: TimeInterval?
    let onPlay: () -> Void
    let onToggleListened: () -> Void
    let onToggleFlag: () -> Void

    @Environment(AudioPlayer.self) private var player

    private var isListened: Bool { status == .listened }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggleListened) {
                Group {
                    if isCurrent, !isListened {
                        LiveChapterStatus(saved: status)
                    } else {
                        ChapterStatusIcon(status: status)
                    }
                }
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(isListened ? "Mark \(title) unlistened" : "Mark \(title) listened")

            Button(action: onPlay) {
                HStack(spacing: 8) {
                    Text(title)
                        .fontWeight(isCurrent ? .semibold : .regular)
                        .foregroundStyle(isCurrent ? Theme.accent : isListened ? Theme.inkSubtle : Theme.inkMuted)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 4)
                    trailingDetails
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityValue(statusDescription)

            FlagButton(title: title, isFlagged: isFlagged, action: onToggleFlag)
        }
        .listRowBackground(Theme.panel)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button(isListened ? "Unlistened" : "Listened",
                   systemImage: isListened ? "arrow.counterclockwise" : "checkmark", action: onToggleListened)
                .tint(Theme.accent)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(isFlagged ? "Unflag" : "Flag", systemImage: isFlagged ? "flag.slash" : "flag", action: onToggleFlag)
                .tint(Theme.hairline)
        }
        .contextMenu {
            Button("Play", systemImage: "play", action: onPlay)
            Button(isListened ? "Mark unlistened" : "Mark listened",
                   systemImage: isListened ? "arrow.counterclockwise" : "checkmark.circle", action: onToggleListened)
            Button(isFlagged ? "Remove flag" : "Flag for review",
                   systemImage: isFlagged ? "flag.slash" : "flag", action: onToggleFlag)
        }
    }

    @ViewBuilder private var trailingDetails: some View {
        if isCurrent {
            Image(systemName: player.isPlaying ? "speaker.wave.2.fill" : "speaker.fill")
                .font(.caption)
                .foregroundStyle(Theme.accent)
                .accessibilityLabel(player.isPlaying ? "Playing" : "Current chapter")
        }
        if let length {
            Text(Duration.seconds(length), format: .time(pattern: length >= 3600 ? .hourMinuteSecond : .minuteSecond))
                .font(.footnote.monospacedDigit())
                .foregroundStyle(Theme.inkSubtle)
        }
    }

    private var statusDescription: String {
        switch status {
        case .listened: "Listened"
        case .partial(let fraction): "\(Int((fraction * 100).rounded()))% played"
        case .unplayed: "Not started"
        }
    }
}

/// A check for listened, a ring for started, an empty circle for not started.
struct ChapterStatusIcon: View {
    let status: ChapterStatus

    var body: some View {
        switch status {
        case .listened:
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(Theme.accent)
        case .partial(let fraction):
            ZStack {
                Circle().stroke(Theme.track, lineWidth: 2.5)
                Circle()
                    .trim(from: 0, to: max(fraction, 0.04))
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 19, height: 19)
        case .unplayed:
            Circle()
                .strokeBorder(Theme.hairline, lineWidth: 1.5)
                .frame(width: 20, height: 20)
        }
    }
}

/// The current chapter's ring, following playback. Its own view, so only it redraws as the time moves.
struct LiveChapterStatus: View {
    let saved: ChapterStatus
    @Environment(AudioPlayer.self) private var player

    var body: some View {
        let fraction = player.duration > 0 ? player.currentTime / player.duration : 0
        ChapterStatusIcon(status: fraction > 0 ? .partial(min(fraction, 1)) : saved)
    }
}

/// A thin listened-progress bar, as on the library cards.
struct ListenedBar: View {
    let value: Double
    let total: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: total > 0 ? geometry.size.width * min(value / total, 1) : 0)
            }
        }
        .frame(height: 3)
    }
}

/// The flag at the end of a chapter or topic row: outlined until flagged, then filled.
/// Visible, because a swipe is hidden and can't be done with a mouse on a Mac.
struct FlagButton: View {
    let title: String
    let isFlagged: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isFlagged ? "flag.fill" : "flag")
                .font(.footnote)
                .foregroundStyle(isFlagged ? Theme.accent : Theme.inkSubtle.opacity(0.6))
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(isFlagged ? "Remove flag from \(title)" : "Flag \(title) for review")
        .sensoryFeedback(.selection, trigger: isFlagged)
    }
}
