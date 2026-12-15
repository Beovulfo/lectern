import AVFoundation
import PlayerCore
import SwiftUI
import UIKit

/// Pick a few seconds of the current episode, add a note, and share them as audio.
struct ShareClipView: View {
    @Environment(AudioPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss

    let chapter: AudioPlayer.LoadedChapter
    @State private var range: ClipRange
    @State private var note = ""
    @State private var isExporting = false
    @State private var shareItems: [Any]?
    @State private var errorMessage: String?
    @State private var includeTranscript = true
    @State private var copiedText = false
    /// The note and transcript, once the clip went to WhatsApp: WhatsApp drops text sent with
    /// audio and iOS comes back here, so a second tap sends the text into WhatsApp.
    @State private var textForWhatsApp: String?
    @State private var message = ""
    @State private var preview = ClipPreview()
    /// Timed lines from the episode's .vtt or .srt file, when it has one.
    @State private var cues: [TranscriptCue]?
    @State private var isTranscribing = false
    @FocusState private var noteFocused: Bool

    init(chapter: AudioPlayer.LoadedChapter, position: TimeInterval, episodeLength: TimeInterval) {
        self.chapter = chapter
        _range = State(initialValue: ClipRange(endingAt: position, episodeLength: episodeLength))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text(chapter.chapter.displayTitle)
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)

                    ClipTrimmer(range: $range, audio: chapter.url)

                    HStack {
                        Text(format(range.start))
                        Spacer()
                        Text("\(Int(range.length.rounded())) s")
                            .foregroundStyle(Theme.accent)
                            .fontWeight(.semibold)
                        Spacer()
                        Text(format(range.end))
                    }
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Theme.inkSubtle)

                    HStack(spacing: 12) {
                        previewButton(.start)
                        previewButton(.end)
                    }

                    transcriptSection

                    Text("WhatsApp sends audio without text, so your note and the transcript are copied: "
                         + "paste them in the chat after the clip.")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSubtle)

                    TextField("Add a note (optional)", text: $note, axis: .vertical)
                        .lineLimit(2...5)
                        .focused($noteFocused)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: Theme.Radius.control).fill(Theme.panel))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Theme.hairline))
                }
                .padding(22)
            }
            .scrollDismissesKeyboard(.interactively)
            .onAppear { player.pause() }
            .onDisappear { preview.stop() }
            .task { cues = loadSidecarCues() }
            .safeAreaInset(edge: .bottom) {
                if let text = textForWhatsApp {
                    sendTextButton(text)
                } else {
                    shareButton
                }
            }
            .background { Theme.background }
            // The trimmer and the two preview buttons need a row's width; past this size they break up.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .navigationTitle("Share a clip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onChange(of: shareItems != nil) { _, ready in
                if ready, let items = shareItems { presentShareSheet(items) }
            }
            .alert("Couldn't make the clip", isPresented: .constant(errorMessage != nil)) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private var shareButton: some View {
        Button(action: share) {
            Group {
                if isTranscribing {
                    Label("Transcribing…", systemImage: "text.bubble")
                } else if isExporting {
                    ProgressView()
                } else {
                    Label("Share clip", systemImage: "square.and.arrow.up")
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        // Dark text on the accent, like the record button: white is hard to read on yellow or green.
        .foregroundStyle(Theme.canvas)
        .disabled(isExporting)
        .padding(.horizontal, 22)
        .padding(.bottom, 8)
        .overlay(alignment: .top) {
            if copiedText {
                Label("Text copied: paste it in the chat", systemImage: "doc.on.clipboard.fill")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSubtle)
                    .offset(y: -26)
                    .transition(.opacity)
            }
        }
    }

    /// Opens WhatsApp with the text ready to send; the chat is picked there.
    private func sendTextButton(_ text: String) -> some View {
        VStack(spacing: 10) {
            Text("Clip sent. Now send the note and transcript.")
                .font(.footnote)
                .foregroundStyle(Theme.inkSubtle)
            Button {
                var components = URLComponents(string: "whatsapp://send")
                components?.queryItems = [URLQueryItem(name: "text", value: text)]
                if let url = components?.url { UIApplication.shared.open(url) }
                dismiss()
            } label: {
                Label("Send the text in WhatsApp", systemImage: "text.bubble")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .foregroundStyle(Theme.canvas)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 8)
    }

    /// The system share sheet, full height from UIKit: share extensions such as WhatsApp's
    /// misbehaved inside a half-height SwiftUI sheet.
    private func presentShareSheet(_ items: [Any]) {
        let scene = UIApplication.shared.connectedScenes
            .first { $0.activationState == .foregroundActive } as? UIWindowScene
        guard var top = scene?.keyWindow?.rootViewController else { shareItems = nil; return }
        while let next = top.presentedViewController { top = next }
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { activity, completed, _, _ in
            shareItems = nil
            guard completed else { return }
            if activity?.rawValue.localizedCaseInsensitiveContains("whatsapp") == true,
               !message.isEmpty {
                textForWhatsApp = message
            } else {
                dismiss()
            }
        }
        top.present(controller, animated: true)
    }

    private func share() {
        noteFocused = false
        isExporting = true
        Task {
            defer { isExporting = false }
            do {
                let url = try await ClipExporter.export(
                    from: chapter.url, range: range, episodeTitle: chapter.chapter.displayTitle
                )
                var transcript: String?
                if includeTranscript {
                    if let cues {
                        transcript = ClipTranscript.text(of: cues, in: range)
                    } else {
                        isTranscribing = true
                        transcript = await NoteTranscriber.transcribe(fileAt: url)
                        isTranscribing = false
                    }
                }
                message = ClipTranscript.message(
                    note: note, transcript: transcript,
                    episodeTitle: chapter.chapter.displayTitle, range: range
                )
                // Some chat apps keep only the file, so the text also goes on the clipboard.
                UIPasteboard.general.string = message
                copiedText = true
                shareItems = [url]
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// "First 5 s" or "Last 5 s": plays that edge of the clip once, then stops. Tap again to stop early.
    private func previewButton(_ edge: ClipPreview.Edge) -> some View {
        let playing = preview.playing == edge
        return Button {
            if playing {
                preview.stop()
            } else {
                preview.play(edge, of: chapter.url, range: range)
            }
        } label: {
            Label(playing ? "Stop" : (edge == .start ? "First 5 s" : "Last 5 s"),
                  systemImage: playing ? "stop.fill" : (edge == .start ? "play.fill" : "forward.end.fill"))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .tint(playing ? Theme.accent : Theme.inkMuted)
        .accessibilityHint(edge == .start ? "Plays the first 5 seconds of the clip" : "Plays the last 5 seconds of the clip")
    }

    @ViewBuilder private var transcriptSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Include the transcript", isOn: $includeTranscript)
                .tint(Theme.accent)
                .foregroundStyle(Theme.ink)
            if includeTranscript {
                if let cues {
                    let text = ClipTranscript.text(of: cues, in: range)
                    Text(text.isEmpty ? "No words in this part of the transcript." : "“\(text)”")
                        .font(.callout)
                        .foregroundStyle(Theme.inkMuted)
                        .lineLimit(6)
                        .animation(.default, value: text)
                } else {
                    Text("Transcribed on your iPhone when you share.")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSubtle)
                }
            }
        }
    }

    /// Cues from "Episode.vtt" or "Episode.srt" next to the audio file, if there is one.
    private func loadSidecarCues() -> [TranscriptCue]? {
        for url in ClipTranscript.sidecarURLs(forEpisodeAt: chapter.url) {
            guard let contents = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let cues = TranscriptParser.parse(contents)
            if !cues.isEmpty { return cues }
        }
        return nil
    }

    private func format(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }
}

/// Adds the Share a clip button to the player's toolbar and the sheet it opens.
struct ClipSharing: ViewModifier {
    @Environment(AudioPlayer.self) private var player
    @State private var isPresented = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Share a clip", systemImage: "waveform.badge.plus") { isPresented = true }
                        .disabled(player.currentChapter == nil)
                }
            }
            .sheet(isPresented: $isPresented) {
                if let chapter = player.currentChapter {
                    ExtrasGate(extra: .clips) {
                        ShareClipView(chapter: chapter, position: player.currentTime, episodeLength: player.duration)
                    }
                    .presentationDetents([.large])
                }
            }
    }
}

extension View {
    func clipSharing() -> some View { modifier(ClipSharing()) }
}

/// Share a clip that ends at a note or bookmark, in any episode of the open playlist.
struct ShareClipFromNoteView: View {
    @Environment(AudioPlayer.self) private var player
    let chapterID: String
    let position: TimeInterval
    @State private var episodeLength: TimeInterval?

    private var chapter: AudioPlayer.LoadedChapter? {
        player.chapters.first { $0.id == chapterID }
    }

    var body: some View {
        if let chapter, let episodeLength {
            ShareClipView(chapter: chapter, position: position, episodeLength: episodeLength)
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { Theme.background }
                .task {
                    guard let chapter else { return }
                    let duration = try? await AVURLAsset(url: chapter.url).load(.duration)
                    episodeLength = duration.map(\.seconds) ?? position
                }
        }
    }
}
