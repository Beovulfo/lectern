import SwiftUI

/// Shown while a voice note records: elapsed time, Done and Cancel.
struct RecordingSheet: View {
    let recorder: VoiceNoteRecorder
    let chapterTitle: String
    let onDone: () -> Void
    /// Saves, then opens the share sheet, for example to ask an AI app about this moment.
    let onShare: () -> Void
    let onCancel: () -> Void
    /// Recording after a topic (Quiz me or Notes): no sharing, and this save button title.
    var isAnswer = false
    var answerSaveTitle = "Save answer"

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

            HStack(spacing: 16) {
                Button("Cancel", role: .cancel, action: onCancel)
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

            if !isAnswer {
                Button("Save and share", systemImage: "square.and.arrow.up", action: onShare)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkMuted)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { Theme.background }
        .presentationDetents([.height(370)])
        .interactiveDismissDisabled()
    }
}
