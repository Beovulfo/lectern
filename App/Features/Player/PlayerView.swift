import PlayerCore
import SwiftUI

/// Now playing: artwork, chapter title, progress, skip and chapter controls, chapter list.
struct PlayerView: View {
    let playlist: PlaylistRecord

    @Environment(AudioPlayer.self) private var player
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var modelContext
    @Environment(NotesStore.self) private var notes
    @State private var showsChapters = false
    @State private var showsNotes = false
    @State private var recorder = VoiceNoteRecorder()
    @State private var wasPlayingBeforeNote = false
    @State private var errorMessage: String?
    @AppStorage("playerWasOpen") private var playerWasOpen = false
    @State private var bookmarkCount = 0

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

            // The hidden copy is always as tall as a two-line title, so the controls below
            // stay put from chapter to chapter.
            ZStack(alignment: .topLeading) {
                titleBlock(title: "Two\nlines").hidden().accessibilityHidden(true)
                titleBlock(title: player.currentChapter?.chapter.displayTitle ?? "No audio files in this folder")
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
            // Three equal columns so the record button sits in the middle.
            HStack(spacing: 0) {
                Button { showsChapters = true } label: {
                    Label("Chapters", systemImage: "list.bullet").frame(maxWidth: .infinity, alignment: .leading)
                }
                HStack(spacing: 14) {
                    Color.clear.frame(width: 40, height: 40)
                    Button("Record a note", systemImage: "mic.fill") { startNote() }
                        .labelStyle(.iconOnly)
                        .font(.title3)
                        .foregroundStyle(Theme.canvas)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(Theme.accent))
                    Button("Bookmark this moment", systemImage: "bookmark") { _ = addBookmark() }
                        .labelStyle(.iconOnly)
                        .symbolEffect(.bounce, value: bookmarkCount)
                        .sensoryFeedback(.success, trigger: bookmarkCount)
                        .foregroundStyle(Theme.accent)
                        .frame(width: 40, height: 40)
                        .background(Circle().strokeBorder(Theme.hairline))
                }
                .disabled(player.currentChapter == nil)
                Button { showsNotes = true } label: {
                    Label("Notes", systemImage: "text.bubble").frame(maxWidth: .infinity, alignment: .trailing)
                }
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
        .clipSharing()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                AirPlayButton()
                    .frame(width: 30, height: 30)
                    .accessibilityLabel("AirPlay")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Sleep timer", selection: Binding(get: { player.sleepTimer },
                                                             set: { player.setSleepTimer($0) })) {
                        Text("Off").tag(SleepTimer?.none)
                        ForEach(SleepTimer.presets, id: \.self) { Text($0.label).tag(SleepTimer?.some($0)) }
                    }
                } label: {
                    Image(systemName: player.sleepTimer == nil ? "moon.zzz" : "moon.zzz.fill")
                }
                .accessibilityLabel("Sleep timer")
                .accessibilityValue(player.sleepTimer?.label ?? "Off")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Speed", selection: $player.rate) {
                        ForEach(Self.speeds, id: \.self) { Text("\($0, specifier: "%g")x").tag($0) }
                    }
                } label: {
                    Text("\(player.rate, specifier: "%g")x").monospacedDigit()
                }
                .accessibilityLabel("Playback speed")
            }
        }
        .sheet(isPresented: $showsChapters) {
            ChapterListView(playlist: playlist)
        }
        .sheet(isPresented: $showsNotes) {
            VoiceNotesView()
        }
        .sheet(isPresented: .constant(recorder.isRecording)) {
            RecordingSheet(
                recorder: recorder,
                chapterTitle: player.currentChapter?.chapter.displayTitle ?? "",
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
            playerWasOpen = true
            QuickActions.shared.addBookmark = { addBookmark() }
            player.onChapterFinished = { [playlist] id in
                if !playlist.finishedChapterIDs.contains(id) { playlist.finishedChapterIDs.append(id) }
            }
        }
        .onChange(of: QuickActions.shared.recordNoteRequested, initial: true) {
            guard QuickActions.shared.recordNoteRequested else { return }
            QuickActions.shared.recordNoteRequested = false
            if !recorder.isRecording { startNote() }
        }
        .onChange(of: player.navigator.currentIndex) { savePosition() }
        .onChange(of: player.isPlaying) { savePosition() }
        // Also every 30 s of listening, in case iOS ends the app while it plays in the background.
        .onChange(of: Int(player.currentTime) / 30) { savePosition() }
        .onChange(of: scenePhase) { savePosition() }
        .onDisappear {
            playerWasOpen = false
            savePosition()
            QuickActions.shared.addBookmark = nil
        }
    }

    private func titleBlock(title: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(chapterCaption)
                .font(.footnote)
                .foregroundStyle(Theme.inkSubtle)
                .lineLimit(1)
            Text(title)
                .font(.title2.weight(.semibold))
                .tracking(-0.4)
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
            Text(playlist.name)
                .font(.subheadline)
                .foregroundStyle(Theme.inkSubtle)
                .lineLimit(1)
        }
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

    /// Adds a bookmark at the current moment; playback carries on.
    private func addBookmark() -> Bool {
        guard let chapter = player.currentChapter?.chapter else { return false }
        do {
            try notes.addBookmark(chapter: chapter, position: player.currentTime)
            bookmarkCount += 1
            return true
        } catch {
            errorMessage = "The bookmark could not be saved in the folder. \(error.localizedDescription)"
            return false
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
        playlist.chapterCount = player.chapters.count
        playlist.currentSectionTitle = player.currentChapter?.chapter.sectionTitle
        // Write now: when iOS closes the app in the background there is no later chance to save.
        try? modelContext.save()
    }
}

private struct ProgressSlider: View {
    let player: AudioPlayer
    @State private var scrubPosition: Double?

    var body: some View {
        VStack(spacing: 6) {
            ScrubBar(
                value: scrubPosition ?? player.currentTime,
                total: max(player.duration, 1),
                onScrub: { scrubPosition = $0 },
                onEnd: {
                    if let target = scrubPosition { player.seek(to: target) }
                    scrubPosition = nil
                }
            )
            // VoiceOver gets a standard adjustable slider.
            .accessibilityRepresentation {
                Slider(value: Binding(get: { player.currentTime }, set: { player.seek(to: $0) }),
                       in: 0...max(player.duration, 1)) { Text("Position") }
            }
            HStack {
                Text(Duration.seconds(scrubPosition ?? player.currentTime), format: .time(pattern: .minuteSecond))
                Spacer()
                if let left = player.sleepTimeLeft {
                    // Sleep timer countdown, centred between the elapsed and remaining times.
                    Label {
                        Text(player.sleepTimer == .endOfChapter
                             ? "End of chapter"
                             : Duration.seconds(left).formatted(.time(pattern: .minuteSecond)))
                    } icon: {
                        Image(systemName: "moon.zzz.fill")
                    }
                    .foregroundStyle(Theme.accent)
                    .accessibilityLabel("Sleep timer")
                    Spacer()
                }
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

/// A thin progress track with a small thumb; the system slider's thumb is too large for this screen.
private struct ScrubBar: View {
    let value: Double
    let total: Double
    let onScrub: (Double) -> Void
    let onEnd: () -> Void
    @State private var isDragging = false

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let fraction = min(max(value / total, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track).frame(height: 4)
                Capsule().fill(Theme.accent).frame(width: width * fraction, height: 4)
                Circle()
                    .fill(Theme.ink)
                    .frame(width: isDragging ? 20 : 14, height: isDragging ? 20 : 14)
                    .offset(x: width * fraction - (isDragging ? 10 : 7))
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        isDragging = true
                        onScrub(min(max(drag.location.x / width, 0), 1) * total)
                    }
                    .onEnded { _ in
                        isDragging = false
                        onEnd()
                    }
            )
            .animation(.easeOut(duration: 0.15), value: isDragging)
        }
        .frame(height: 28)
    }
}
