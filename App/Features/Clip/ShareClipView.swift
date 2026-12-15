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
    /// Optional: a video keeps the note and transcript visible in apps that drop text sent with audio.
    @AppStorage("clipAsVideo") private var asVideo = false
    @State private var copiedText = false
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

                    ClipTrimmer(range: $range)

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

                    Picker("Share as", selection: $asVideo) {
                        Text("Audio").tag(false)
                        Text("Video with text").tag(true)
                    }
                    .pickerStyle(.segmented)

                    Text(asVideo
                         ? "The note and transcript appear on screen in the video, and are copied too."
                         : "WhatsApp sends audio without text, so your note and the transcript are copied: "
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
            .background { Theme.background }
            .navigationTitle("Share a clip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .sheet(isPresented: Binding(get: { shareItems != nil }, set: { if !$0 { shareItems = nil } })) {
                ActivitySheet(items: shareItems ?? []) { completed in
                    if completed { dismiss() }
                }
                .presentationDetents([.medium, .large])
            }
            .alert("Couldn't make the clip", isPresented: .constant(errorMessage != nil)) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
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
                let message = ClipTranscript.message(
                    note: note, transcript: transcript,
                    episodeTitle: chapter.chapter.displayTitle, range: range
                )
                // Some chat apps keep only the file, so the text also goes on the clipboard.
                UIPasteboard.general.string = message
                copiedText = true
                if asVideo {
                    let card = ClipCard(
                        note: note.trimmingCharacters(in: .whitespacesAndNewlines),
                        transcript: transcript,
                        episodeTitle: chapter.chapter.displayTitle,
                        playlistName: player.playlistName,
                        timeLabel: format(range.start)
                    )
                    guard let image = card.image() else { throw ClipVideoMaker.MakeError.cannotWrite }
                    let video = try await ClipVideoMaker.makeVideo(audio: url, card: image)
                    shareItems = [video]
                } else {
                    shareItems = [url]
                }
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

/// A track around the clip with two handles for its start and end.
private struct ClipTrimmer: View {
    @Binding var range: ClipRange

    /// The stretch of the episode shown on the track: the clip with room to grow on both sides.
    private var window: ClosedRange<TimeInterval> {
        let center = (range.start + range.end) / 2
        let half = ClipRange.maximumLength * 0.75
        let lower = max(0, min(center - half, range.episodeLength - half * 2))
        return lower...min(range.episodeLength, lower + half * 2)
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let span = max(window.upperBound - window.lowerBound, 1)
            let place = { (seconds: TimeInterval) in CGFloat((seconds - window.lowerBound) / span) * width }
            let time = { (point: CGFloat) in window.lowerBound + TimeInterval(point / width) * span }

            ZStack(alignment: .leading) {
                bars(width: width)
                    .foregroundStyle(Theme.track)
                bars(width: width)
                    .foregroundStyle(Theme.accent)
                    .mask(alignment: .leading) {
                        Rectangle()
                            .frame(width: max(place(range.end) - place(range.start), 0))
                            .offset(x: place(range.start))
                    }
                handle
                    .position(x: place(range.start), y: geo.size.height / 2)
                    .gesture(DragGesture().onChanged { range.setStart(time($0.location.x)) })
                    .accessibilityElement()
                    .accessibilityLabel("Clip start")
                    .accessibilityAdjustableAction { direction in
                        range.setStart(range.start + (direction == .increment ? 1 : -1))
                    }
                handle
                    .position(x: place(range.end), y: geo.size.height / 2)
                    .gesture(DragGesture().onChanged { range.setEnd(time($0.location.x)) })
                    .accessibilityElement()
                    .accessibilityLabel("Clip end")
                    .accessibilityAdjustableAction { direction in
                        range.setEnd(range.end + (direction == .increment ? 1 : -1))
                    }
            }
        }
        .frame(height: 64)
        .sensoryFeedback(.selection, trigger: Int(range.length))
    }

    /// Decorative sound bars along the track.
    private func bars(width: CGFloat) -> some View {
        let count = max(Int(width / 5), 1)
        return HStack(alignment: .center, spacing: 2) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .frame(width: 3, height: 10 + 34 * abs(sin(Double(index) * 0.7) * cos(Double(index) * 0.23)))
            }
        }
        .frame(width: width, height: 64, alignment: .leading)
    }

    private var handle: some View {
        Capsule()
            .fill(Theme.ink)
            .frame(width: 6, height: 60)
            .shadow(color: .black.opacity(0.4), radius: 3)
            .frame(width: 32, height: 64)
            .contentShape(Rectangle())
    }
}

/// The system share sheet, for WhatsApp, Messages, Mail and the rest.
private struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    let onFinish: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in onFinish(completed) }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
