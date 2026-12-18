import SwiftUI

/// Shown while a voice note records: elapsed time, Save, Try again, and Cancel (Skip at a pause).
struct RecordingSheet: View {
    let recorder: VoiceNoteRecorder
    let chapterTitle: String
    let onDone: () -> Void
    /// Saves, then opens the share sheet, for example to ask an AI app about this moment.
    let onShare: () -> Void
    let onCancel: () -> Void
    /// Throws the take away and records again.
    let onRetry: () -> Void
    /// Recording after a topic (Recall or Notes): Skip replaces Cancel.
    var isAnswer = false
    var allowsSharing = true
    var answerSaveTitle = "Save answer"
    /// Hands-free: the mic ends by itself, so show what can be said instead of tapped.
    var listensForCommands = false

    @State private var pulse = false

    var body: some View {
        VStack(spacing: 22) {
            Text(chapterTitle)
                .font(.footnote)
                .foregroundStyle(Theme.inkSubtle)
                .lineLimit(1)

            Circle()
                .fill(Color(hex: 0xDA121A))
                .frame(width: 18, height: 18)
                .scaleEffect(pulse ? 1.25 : 0.85)
                .opacity(pulse ? 1 : 0.6)
                .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: pulse)
                .onAppear { pulse = true }
                .accessibilityHidden(true)

            Text(Duration.seconds(recorder.elapsed), format: .time(pattern: .minuteSecond))
                .font(.system(size: 44, weight: .semibold).monospacedDigit())
                .foregroundStyle(Theme.ink)
                .accessibilityLabel("Recording")

            if listensForCommands {
                VoiceCommandHint()
            } else if recorder.isHandsFree {
                Text("Voice controls aren’t ready. Use the buttons or pause for 3 seconds to save.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.inkMuted)
            }

            HStack(spacing: 16) {
                // At a pause, not answering is "Skip": no note, playback goes on.
                Button(isAnswer ? "Skip" : "Cancel", role: .cancel, action: onCancel)
                    .foregroundStyle(Theme.inkSubtle)
                    .frame(maxWidth: .infinity)
                Button(action: onDone) {
                    Text(isAnswer ? answerSaveTitle : "Save note")
                        .font(.headline)
                        .foregroundStyle(Theme.canvas)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Capsule().fill(Theme.accent))
                }
            }

            HStack(spacing: 24) {
                Button("Try again", systemImage: "arrow.counterclockwise", action: onRetry)
                if allowsSharing {
                    Button("Save and share", systemImage: "square.and.arrow.up", action: onShare)
                }
            }
            .font(.subheadline)
            .foregroundStyle(Theme.inkMuted)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { Theme.background }
        .presentationDetents([.height(isAnswer ? 450 : 370)])
        .interactiveDismissDisabled()
    }
}

/// What can be said while hands-free listens: the same three choices as the buttons below it.
struct VoiceCommandHint: View {
    private struct Command {
        let word: String
        let does: String
        let icon: String
    }

    private static let commands = [
        Command(word: "save", does: "keep it", icon: "checkmark"),
        Command(word: "retry", does: "start over", icon: "arrow.counterclockwise"),
        Command(word: "skip", does: "no note", icon: "forward")
    ]

    var body: some View {
        VStack(spacing: 8) {
            Text("Say")
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .tracking(1.2)
                .foregroundStyle(Theme.inkSubtle)
            HStack(spacing: 18) {
                ForEach(Self.commands, id: \.word) { command in
                    VStack(spacing: 2) {
                        Label("\u{201C}\(command.word)\u{201D}", systemImage: command.icon)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.ink)
                        Text(command.does)
                            .font(.caption2)
                            .foregroundStyle(Theme.inkMuted)
                    }
                }
            }
            Text("Or stop talking for 3 seconds to save. Say nothing for 5 seconds to skip.")
                .font(.caption2)
                .foregroundStyle(Theme.inkSubtle)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Say save, retry or skip. "
                            + "Or stop talking for 3 seconds to save. Say nothing for 5 seconds to skip.")
    }
}

