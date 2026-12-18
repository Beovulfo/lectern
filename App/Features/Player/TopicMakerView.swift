import PlayerCore
import SwiftUI
import UIKit

/// "Make topics with your AI": share the transcript with a ready prompt to any AI app, then paste
/// its answer back. Lectern reads the topics from it and saves them next to the episode as
/// "Episode.chapters.vtt". Nothing is sent anywhere by Lectern itself.
struct TopicMakerView: View {
    let audio: URL
    let episodeTitle: String
    let duration: TimeInterval

    @Environment(AudioPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var cues: [TranscriptCue] = []
    @State private var copied = false
    @State private var result: Result?

    private enum Result: Equatable {
        case saved(Int)
        case nothingFound
        case failed(String)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("Your AI reads the transcript and splits the episode into chapters. You do it once; "
                         + "after that you can jump straight to each chapter.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkMuted)

                    step(1, title: "Send the transcript to your AI",
                         detail: "ChatGPT, Claude, Gemini or any other. The prompt is included.") {
                        if cues.isEmpty {
                            Label("This episode has no transcript yet. Transcribe it in the player first.",
                                  systemImage: "text.badge.xmark")
                                .font(.footnote)
                                .foregroundStyle(Theme.inkSubtle)
                        } else {
                            HStack(spacing: 10) {
                                ShareLink(item: promptText) {
                                    Label("Share", systemImage: "square.and.arrow.up")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(Theme.accent)
                                .foregroundStyle(Theme.canvas)
                                Button(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") {
                                    UIPasteboard.general.string = promptText
                                    copied = true
                                }
                                .frame(maxWidth: .infinity)
                                .buttonStyle(.bordered)
                                .tint(Theme.inkMuted)
                            }
                            .controlSize(.large)
                        }
                    }

                    step(2, title: "Copy the AI's answer, then paste it here",
                         detail: "The whole answer is fine; Lectern finds the times and titles in it.") {
                        PasteButton(payloadType: String.self) { strings in
                            Task { @MainActor in save(strings.joined(separator: "\n")) }
                        }
                        .buttonBorderShape(.capsule)
                        .tint(Theme.accent)
                        resultView
                    }

                    Text("Chapters are saved as \u{201C}\(TopicFile.sidecarURL(forEpisodeAt: audio).lastPathComponent)\u{201D} "
                         + "next to the episode. You can also make that file yourself.")
                        .font(.caption)
                        .foregroundStyle(Theme.inkSubtle)
                }
                .padding(20)
            }
            .background { Theme.background }
            .navigationTitle("Chapters with your AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.keyboardShortcut(.cancelAction) }
                .sharedBackgroundVisibility(.hidden)
            }
            .task { cues = TranscriptFiles.cues(for: audio) }
            .sensoryFeedback(trigger: result) { _, new in
                if case .saved = new { .success } else if new != nil { .warning } else { nil }
            }
        }
    }

    private var promptText: String { TopicPrompt.text(episodeTitle: episodeTitle, cues: cues) }

    @ViewBuilder private var resultView: some View {
        switch result {
        case .saved(let count):
            Label("\(count) chapters saved", systemImage: "checkmark.circle.fill")
                .foregroundStyle(Theme.accent)
                .font(.subheadline.weight(.semibold))
        case .nothingFound:
            Label("No chapters found in that text. Copy the AI's whole answer and paste again.",
                  systemImage: "exclamationmark.triangle")
                .foregroundStyle(Theme.inkMuted)
                .font(.footnote)
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle")
                .foregroundStyle(Theme.inkMuted)
                .font(.footnote)
        case nil:
            EmptyView()
        }
    }

    private func step(_ number: Int, title: String, detail: String,
                      @ViewBuilder content: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text("\(number)")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Theme.canvas)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Theme.accent))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline).foregroundStyle(Theme.ink)
                    Text(detail).font(.footnote).foregroundStyle(Theme.inkSubtle)
                }
                content()
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.panel)
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.hairline))
        }
    }

    private func save(_ answer: String) {
        let topics = TopicFile.parse(answer)
        guard !topics.isEmpty else {
            result = .nothingFound
            return
        }
        do {
            try TopicFiles.save(topics, for: audio, duration: duration > 0 ? duration : nil)
            player.showTopics(topics, for: audio)
            result = .saved(topics.count)
        } catch {
            result = .failed("The chapters could not be saved. \(error.localizedDescription)")
        }
    }
}
