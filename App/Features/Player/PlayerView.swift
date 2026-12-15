import PlayerCore
import SwiftUI

/// Now playing: artwork, chapter title, progress, skip and chapter controls, chapter list.
struct PlayerView: View {
    let playlist: PlaylistRecord

    @Environment(AudioPlayer.self) private var player
    @Environment(\.scenePhase) private var scenePhase
    @Environment(NotesStore.self) private var notes
    @State private var showsChapters = false
    @State private var showsNotes = false
    @State private var recorder = VoiceNoteRecorder()
    @State private var wasPlayingBeforeNote = false
    @State private var errorMessage: String?

    private static let speeds: [Float] = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]

    var body: some View {
        @Bindable var player = player

        VStack(spacing: 0) {
            Image("Artwork")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 260)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.artwork))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.artwork)
                        .strokeBorder(Theme.hairline, lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.5), radius: 20, y: 16)
                .accessibilityHidden(true)
                .padding(.top, 24)

            VStack(alignment: .leading, spacing: 4) {
                Text(chapterCaption)
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSubtle)
                Text(player.currentChapter?.chapter.title ?? "No audio files in this folder")
                    .font(.title2.weight(.semibold))
                    .tracking(-0.4)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                Text(playlist.name)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSubtle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 28)

            ProgressSlider(player: player)
                .padding(.top, 20)

            HStack {
                Button("Previous chapter", systemImage: "backward.end.fill") { player.previousChapter() }
                    .disabled(player.chapters.isEmpty)
                    .labelStyle(.iconOnly)
                    .foregroundStyle(Theme.inkMuted)
                Spacer(minLength: 4)
                skipButton(.back30)
                skipButton(.back15)
                Spacer(minLength: 4)
                Button(player.isPlaying ? "Pause" : "Play",
                       systemImage: player.isPlaying ? "pause.fill" : "play.fill") {
                    player.togglePlayPause()
                }
                .labelStyle(.iconOnly)
                .buttonStyle(PlayButtonStyle())
                Spacer(minLength: 4)
                skipButton(.forward15)
                skipButton(.forward30)
                Spacer(minLength: 4)
                Button("Next chapter", systemImage: "forward.end.fill") { player.nextChapter() }
                    .disabled(!player.navigator.hasNext)
                    .labelStyle(.iconOnly)
                    .foregroundStyle(Theme.inkMuted)
            }
            .padding(.top, 20)

            Spacer()

            Divider().overlay(Theme.track)
            HStack {
                Button("Chapters") { showsChapters = true }
                Spacer()
                Button("Record a note", systemImage: "mic.fill") { startNote() }
                    .labelStyle(.iconOnly)
                    .font(.title3)
                    .foregroundStyle(Theme.canvas)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(Theme.accent))
                    .disabled(player.currentChapter == nil)
                Spacer()
                Button("Notes") { showsNotes = true }
                    .padding(.trailing, 12)
                Menu {
                    Picker("Speed", selection: $player.rate) {
                        ForEach(Self.speeds, id: \.self) { Text("\($0, specifier: "%g")x").tag($0) }
                    }
                } label: {
                    Text("\(player.rate, specifier: "%g")x").monospacedDigit()
                }
                .accessibilityLabel("Playback speed")
            }
            .font(.subheadline)
            .foregroundStyle(Theme.inkSubtle)
            .padding(.top, 14)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 12)
        .background { Theme.background }
        .navigationTitle(playlist.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .sheet(isPresented: $showsChapters) {
            ChapterListView(playlist: playlist)
        }
        .sheet(isPresented: $showsNotes) {
            VoiceNotesView()
        }
        .sheet(isPresented: .constant(recorder.isRecording)) {
            RecordingSheet(
                recorder: recorder,
                chapterTitle: player.currentChapter?.chapter.title ?? "",
                onDone: saveNote,
                onCancel: cancelNote
            )
        }
        .alert("Voice note", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .onAppear {
            player.onChapterFinished = { [playlist] id in
                if !playlist.finishedChapterIDs.contains(id) { playlist.finishedChapterIDs.append(id) }
            }
        }
        .onChange(of: player.navigator.currentIndex) { savePosition() }
        .onChange(of: player.isPlaying) { savePosition() }
        .onChange(of: scenePhase) { savePosition() }
        .onDisappear { savePosition() }
    }

    private func skipButton(_ interval: SkipInterval) -> some View {
        Button {
            player.skip(interval)
        } label: {
            Text(interval.seconds < 0 ? "−\(Int(-interval.seconds))" : "+\(Int(interval.seconds))")
        }
        .buttonStyle(PanelButtonStyle())
        .accessibilityLabel(interval.label)
    }

    /// "Chapter 3 of 12", with the subfolder in front when the chapter is in one.
    private var chapterCaption: String {
        let position = "Chapter \(player.navigator.currentIndex + 1) of \(player.chapters.count)"
        guard let section = player.currentChapter?.chapter.sectionTitle else { return position }
        return "\(section) · \(position)"
    }

    // MARK: Voice notes

    private func startNote() {
        wasPlayingBeforeNote = player.isPlaying
        player.pause()
        Task {
            do {
                try await recorder.start()
            } catch {
                errorMessage = error.localizedDescription
                if wasPlayingBeforeNote { player.play() }
            }
        }
    }

    private func saveNote() {
        defer { resumeAfterNote() }
        guard let recording = recorder.stop(), let chapter = player.currentChapter?.chapter else { return }
        do {
            try notes.add(recordingAt: recording.url, duration: recording.duration,
                          chapter: chapter, position: player.currentTime)
        } catch {
            errorMessage = "The note could not be saved in the folder. \(error.localizedDescription)"
        }
    }

    private func cancelNote() {
        recorder.cancel()
        resumeAfterNote()
    }

    private func resumeAfterNote() {
        if wasPlayingBeforeNote { player.play() }
    }

    private func savePosition() {
        playlist.currentChapterIndex = player.navigator.currentIndex
        playlist.positionSeconds = player.currentTime
        playlist.lastPlayedAt = .now
    }
}

private struct ProgressSlider: View {
    let player: AudioPlayer
    @State private var scrubPosition: Double?

    var body: some View {
        VStack(spacing: 6) {
            Slider(
                value: Binding(
                    get: { scrubPosition ?? player.currentTime },
                    set: { scrubPosition = $0 }
                ),
                in: 0...max(player.duration, 1)
            ) { editing in
                if !editing, let target = scrubPosition {
                    player.seek(to: target)
                    scrubPosition = nil
                }
            }
            .tint(Theme.accent)
            HStack {
                Text(Duration.seconds(scrubPosition ?? player.currentTime), format: .time(pattern: .minuteSecond))
                Spacer()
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
