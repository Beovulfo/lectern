import PlayerCore
import SwiftUI

/// Now playing: artwork, chapter title, progress, skip and chapter controls, chapter list.
struct PlayerView: View {
    let playlist: PlaylistRecord

    @Environment(AudioPlayer.self) var player
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var modelContext
    @Environment(NotesStore.self) var notes
    @State private var showsChapters = false
    @State private var showsNotes = false
    @State private var showsClip = false
    @State private var recorder = VoiceNoteRecorder()
    @State private var wasPlayingBeforeNote = false
    @State private var errorMessage: String?
    /// The error is the mic being off for Lectern: the alert offers Settings.
    @State private var micDenied = false
    @AppStorage("playerWasOpen") private var playerWasOpen = false
    @State private var bookmarkCount = 0
    @State private var noteToShare: PendingNoteShare?

    private static let speeds: [Float] = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]

    var body: some View {
        @Bindable var player = player

        VStack(spacing: 0) {
            NowPlayingHeader(
                caption: chapterCaption,
                title: player.currentChapter?.chapter.displayTitle ?? "No audio files in this folder",
                playlistName: playlist.name,
                artwork: player.currentChapter.flatMap { player.artworkImage(for: $0) }
            )
            .padding(.top, 4)

            // With topics the scrub bar is the episode's map, so the chapter strip steps aside:
            // one bar on screen, and "Chapter 3 of 5" above still says where you are.
            if player.chapters.count > 1, player.markers.count < 2 {
                ChapterStrip(titles: player.chapters.map(\.chapter.displayTitle),
                             current: player.navigator.currentIndex) { player.playChapter(at: $0) }
                    // A taller touch area than the bar it draws; the layout keeps the old spacing.
                    .padding(.top, 10)
                    .padding(.bottom, -6)
            }

            // The transcript (or the waves) sits right on the background: no card around it.
            // Waves and the scrub bar follow the time twice a second; with the screen locked or
            // the app in the background nobody sees them, so they stop to save battery.
            Group {
                if scenePhase != .background { WaveformView(player: player) } else { Color.clear }
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 200, maxHeight: .infinity)
            .padding(.top, 12)

            // Bookmark, clip and notes sit small above the bar; bookmark jumps on the left.
            HStack(spacing: 0) {
                if !bookmarkSpots.isEmpty { bookmarkJumps }
                Spacer(minLength: 0)
                studyActions
            }
            .padding(.top, 10)

            Group {
                if scenePhase != .background {
                    ProgressSlider(player: player, marks: chapterMarks, topics: player.markers)
                } else {
                    Color.clear
                }
            }
                .padding(.top, 6)

            // One row at the bottom, where the thumb rests: Chapters, the skips around Play, Record.
            // Play is the only round shape. Chapters also change from the strip under the title.
            HStack {
                iconButton("Chapters", systemImage: "list.bullet") { showsChapters = true }
                Spacer(minLength: 4)
                SkipButton(interval: .back10)
                Spacer(minLength: 4)
                Button(player.isPlaying ? "Pause" : "Play",
                       systemImage: player.isPlaying ? "pause.fill" : "play.fill") {
                    player.togglePlayPause()
                }
                .labelStyle(.iconOnly)
                .buttonStyle(PlayButtonStyle())
                Spacer(minLength: 4)
                SkipButton(interval: .forward10)
                Spacer(minLength: 4)
                recordButton
            }
            .padding(.top, 12)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 12)
        .background { Theme.background }
        // No title: the playlist name sits under the chapter title, and the toolbar needs the room.
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .clipSharing(isPresented: $showsClip)
        .toolbar {
            // Plain glyphs, no Liquid Glass: on iOS 26 neighbouring toolbar items otherwise share
            // one capsule and read as a single button. Same rule everywhere in the app.
            ToolbarItem(placement: .topBarTrailing) {
                AirPlayButton()
                    .frame(width: 30, height: 30)
                    .accessibilityLabel("AirPlay")
            }
            .sharedBackgroundVisibility(.hidden)
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Sleep timer", selection: Binding(get: { player.sleepTimer },
                                                             set: { player.setSleepTimer($0) })) {
                        Text("Off").tag(SleepTimer?.none)
                        ForEach(SleepTimer.presets, id: \.self) { Text($0.label).tag(SleepTimer?.some($0)) }
                    }
                } label: {
                    // Muted when off, accent when set, like the sparkles.
                    Image(systemName: player.sleepTimer == nil ? "moon.zzz" : "moon.zzz.fill")
                        .foregroundStyle(player.sleepTimer == nil ? Theme.inkMuted : Theme.accent)
                }
                .accessibilityLabel("Sleep timer")
                .accessibilityValue(player.sleepTimer?.label ?? "Off")
            }
            .sharedBackgroundVisibility(.hidden)
            if player.currentChapter != nil {
                ToolbarItem(placement: .topBarTrailing) { QuizMenu() }
                    .sharedBackgroundVisibility(.hidden)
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
            .sharedBackgroundVisibility(.hidden)
        }
        .sheet(isPresented: $showsChapters) {
            ChapterListView(playlist: playlist) { player.play($0, in: playlist) }
        }
        .sheet(isPresented: $showsNotes) {
            VoiceNotesView()
        }
        .sheet(isPresented: .constant(recorder.isRecording)) {
            RecordingSheet(
                recorder: recorder,
                chapterTitle: player.quiz.prompt.map { "\(QuizTurnCard.caption(player.quizMode)) · \($0.title)" }
                    ?? player.currentChapter?.chapter.displayTitle ?? "",
                onDone: { saveNote() },
                onShare: { saveNote(share: true) },
                onCancel: cancelNote,
                isAnswer: player.quiz.prompt != nil,
                answerSaveTitle: player.quizMode.kind == .notes ? "Save note" : "Save answer"
            )
        }
        .noteSharing($noteToShare)
        .alert("Voice note", isPresented: .constant(errorMessage != nil)) {
            if micDenied {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    errorMessage = nil
                }
            }
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .onAppear {
            playerWasOpen = true
            QuickActions.shared.addBookmark = { addBookmark() }
            QuickActions.shared.finishAnswer = { finishAnswer() }
        }
        .onChange(of: QuickActions.shared.recordNoteRequested, initial: true) {
            guard QuickActions.shared.recordNoteRequested else { return }
            QuickActions.shared.recordNoteRequested = false
            if !recorder.isRecording { startNote() }
        }
        .onChange(of: player.navigator.currentIndex) { savePosition() }
        // Hands-free: the mic opens by itself after the chime.
        .onChange(of: player.quiz.prompt?.id) { openMicHandsFree() }
        .onChange(of: player.isPlaying) { savePosition() }
        // Also every 30 s, in case iOS ends the app while it plays in the background. A timer, not
        // a check on the time: reading the time here redrew the whole player twice a second.
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                if player.isPlaying { savePosition() }
            }
        }
        .onChange(of: scenePhase) { savePosition() }
        .onDisappear {
            playerWasOpen = false
            savePosition()
            QuickActions.shared.addBookmark = nil
            QuickActions.shared.finishAnswer = nil
        }
    }

    /// Bookmark, clip and notes: small icons above the bar, the bookmark and clip in the accent.
    private var studyActions: some View {
        HStack(spacing: 6) {
            iconButton("Bookmark", spoken: "Bookmark this moment", systemImage: "bookmark.fill",
                       tint: Theme.accent, size: 44) { _ = addBookmark() }
                .symbolEffect(.bounce, value: bookmarkCount)
                .sensoryFeedback(.success, trigger: bookmarkCount)
                .disabled(player.currentChapter == nil)
            iconButton("Clip", spoken: "Share a clip", systemImage: "waveform.badge.plus",
                       tint: Theme.accent, size: 44) { showsClip = true }
                .disabled(player.currentChapter == nil)
            iconButton("Notes", systemImage: "text.bubble", size: 44) { showsNotes = true }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// A line mic in the accent, no circle: Play stays the only round shape. It turns red while
    /// recording and glows when Recall or Lectern mode waits for an answer.
    private var recordButton: some View {
        Button { startNote() } label: {
            Image(systemName: recorder.isRecording ? "mic.fill" : "mic")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(recorder.isRecording ? Color.red : Theme.accent)
                .frame(width: 56, height: 56)
                .contentShape(Rectangle())
                .background { QuizMicGlow(isOn: player.quiz.prompt != nil) }
        }
        .buttonStyle(.plain)
        .help("Record a note")
        .accessibilityLabel("Record a note")
        .disabled(player.currentChapter == nil)
    }

    /// An icon alone, no label and no shape: the name shows on hover (Mac, iPad pointer) and is what
    /// VoiceOver reads. `spoken` is the longer name VoiceOver and the UI tests use.
    private func iconButton(_ title: String, spoken: String? = nil, systemImage: String,
                            tint: Color? = nil, size: CGFloat = 56, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size > 50 ? 22 : 19, weight: .light))
                .foregroundStyle(tint ?? Theme.inkMuted)
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(spoken ?? title)
    }

    /// "Chapter 3 of 12", with the subfolder in front when the chapter is in one, and
    /// "3 left" while playing only what's left or what's flagged.
    private var chapterCaption: String {
        var caption = "Chapter \(player.navigator.currentIndex + 1) of \(player.chapters.count)"
        if let section = player.currentChapter?.chapter.sectionTitle { caption = "\(section) · \(caption)" }
        if let left = player.navigator.focusRemaining { caption += " · \(left) left" }
        return caption
    }

    private func savePosition() {
        playlist.savePosition(of: player)
        // Write now: when iOS closes the app in the background there is no later chance to save.
        try? modelContext.save()
    }
}

// MARK: Voice notes and bookmarks

extension PlayerView {
    private func startNote(handsFree: Bool = false) {
        wasPlayingBeforeNote = player.isPlaying
        player.pause()
        Task {
            do {
                // Hands-free stops by itself: saved once the person has spoken, dropped if they said nothing.
                try await recorder.start(onSilence: handsFree ? { spoke in spoke ? saveNote() : skipQuestion() } : nil,
                                         handsFree: player.quizMode.kind == .notes ? .note : .answer)
            } catch {
                micDenied = (error as? VoiceNoteRecorder.RecorderError) == .permissionDenied
                errorMessage = error.localizedDescription
                // Hands-free (the phone may be in a pocket): play on rather than stop at every topic.
                if handsFree { skipQuestion() } else if wasPlayingBeforeNote { player.play() }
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

    /// With `share`, playback stays paused and the note opens in the share sheet once transcribed.
    private func saveNote(share: Bool = false) {
        guard let recording = recorder.stop(), let current = player.currentChapter else {
            resumeAfterNote()
            return
        }
        if !share { resumeAfterNote() }
        do {
            let note = try notes.add(recordingAt: recording.url, duration: recording.duration,
                                     chapter: current.chapter, position: player.currentTime,
                                     dropIfSkip: player.quiz.prompt != nil)
            if let note, player.quiz.prompt != nil {
                player.answerQuiz(noteID: note.id)
            } else if share, let note {
                noteToShare = PendingNoteShare(
                    noteID: note.id, episodeTitle: current.chapter.displayTitle, playlistName: player.playlistName,
                    episodeURL: current.url, episodeLength: player.duration, position: note.entry.position
                )
            }
        } catch {
            errorMessage = "The note could not be saved in the folder. \(error.localizedDescription)"
        }
    }

    private func cancelNote() {
        recorder.cancel()
        resumeAfterNote()
    }

    // MARK: Recall

    /// Hands-free: the mic opens by itself, just after the chime.
    private func openMicHandsFree() {
        guard player.quiz.prompt != nil, player.quizMode.opensMic, !recorder.isRecording else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            if player.quiz.prompt != nil, !recorder.isRecording { startNote(handsFree: true) }
        }
    }

    /// Nothing said: drop the recording and play on after a soft tone, as Skip does.
    private func skipQuestion() {
        recorder.cancel()
        QuizChime.shared.play()
        player.skipQuizQuestion()
    }

    /// A press on the AirPods while answering saves the answer.
    private func finishAnswer() -> Bool {
        guard recorder.isRecording, player.quiz.prompt != nil else { return false }
        saveNote()
        return true
    }

    private func resumeAfterNote() {
        if wasPlayingBeforeNote { player.play() }
    }

}
