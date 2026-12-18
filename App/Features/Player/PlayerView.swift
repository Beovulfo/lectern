import PlayerCore
import SwiftUI

/// Now playing: artwork, chapter title, progress, skip and chapter controls, chapter list.
struct PlayerView: View {
    let playlist: PlaylistRecord

    @Environment(AudioPlayer.self) var player
    @Environment(\.scenePhase) var scenePhase
    @Environment(\.modelContext) private var modelContext
    @Environment(NotesStore.self) var notes
    @State var showsChapters = false
    @State var showsArtwork = false
    @State private var showsNotes = false
    @State private var showsClip = false
    @State private var recorder = VoiceNoteRecorder()
    @State private var wasPlayingBeforeNote = false
    @State private var errorMessage: String?
    /// The error is the mic being off for Lectern: the alert offers Settings.
    @State private var micDenied = false
    @AppStorage("playerWasOpen") private var playerWasOpen = false
    @State var bookmarkCount = 0
    @State private var noteToShare: PendingNoteShare?
    /// True in a wide, short window (iPad on its side, a resized Mac window).
    @State var isWide = false

    private static let speeds: [Float] = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]

    var body: some View {
        @Bindable var player = player

        adaptiveLayout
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
        .sheet(isPresented: $showsArtwork) {
            PlayerArtworkSheet(playlist: playlist) { player.changeArtwork($0) }
        }
        .sheet(isPresented: .constant(recorder.isRecording)) {
            RecordingSheet(
                recorder: recorder,
                chapterTitle: player.quiz.prompt.map { "\(QuizTurnCard.caption(player.quizMode)) · \($0.title)" }
                    ?? player.currentChapter?.chapter.displayTitle ?? "",
                onDone: { saveNote() },
                onShare: { saveNote(share: true) },
                onCancel: { if player.quiz.prompt != nil { skipQuestion() } else { cancelNote() } },
                onRetry: retryNote,
                isAnswer: player.quiz.prompt != nil,
                allowsSharing: player.quiz.prompt == nil || player.quizMode.kind == .notes,
                answerSaveTitle: player.quizMode.kind == .notes ? "Save note" : "Save answer",
                listensForCommands: recorder.isListeningForCommands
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
            QuickActions.shared.skipAnswer = { skipAnswer() }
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
            QuickActions.shared.skipAnswer = nil
        }
    }

    /// Clip and notes: small icons above the bar, the clip in the accent.
    var studyActions: some View {
        HStack(spacing: 6) {
            iconButton("Clip", spoken: "Share a clip", systemImage: "waveform.badge.plus",
                       tint: Theme.accent, size: 44) { showsClip = true }
                .disabled(player.currentChapter == nil)
            iconButton("Notes", systemImage: "text.bubble", size: 44) { showsNotes = true }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// A line mic in the accent, no circle: Play stays the only round shape. It turns red while
    /// recording and glows when Recall or Lectern mode waits for an answer.
    var recordButton: some View {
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
    func iconButton(_ title: String, spoken: String? = nil, systemImage: String,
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

    /// "Episode 3 of 12", with the subfolder in front when the episode is in one, and
    /// "3 left" while playing only what's left or what's flagged.
    var chapterCaption: String {
        var caption = "Episode \(player.navigator.currentIndex + 1) of \(player.chapters.count)"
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
    private func startNote() {
        guard !recorder.isRecording else { return }
        let promptID = player.quiz.prompt?.id
        let chapterID = player.currentChapter?.id
        let handsFree = promptID != nil && player.quizMode.opensMic
        wasPlayingBeforeNote = player.isPlaying
        player.pause()
        Task {
            do {
                // Hands-free stops by itself: saved once the person has spoken and gone quiet or said
                // "save", recorded again on "try again", dropped (playing on) on "skip" or nothing said.
                let onEnd: ((HandsFreeListener.End) -> Void)? = handsFree ? { end in
                    guard player.currentChapter?.id == chapterID, player.quiz.prompt?.id == promptID else { return }
                    switch end {
                    case .spoke, .save: saveNote()
                    case .retry: retryNote()
                    case .skip, .nothingSaid: skipQuestion()
                    }
                } : nil
                try await recorder.start(onEnd: onEnd, timing: player.quizMode.kind == .notes ? .note : .answer) {
                    playerWasOpen && player.currentChapter?.id == chapterID && player.quiz.prompt?.id == promptID
                        && !player.isPlaying && (!handsFree || player.quizMode.opensMic)
                }
            } catch {
                guard player.currentChapter?.id == chapterID, player.quiz.prompt?.id == promptID else { return }
                micDenied = (error as? VoiceNoteRecorder.RecorderError) == .permissionDenied
                errorMessage = error.localizedDescription
                // Hands-free (the phone may be in a pocket): play on rather than stop at every topic.
                if handsFree { skipQuestion() } else if wasPlayingBeforeNote { player.play() }
            }
        }
    }

    /// Adds a bookmark at the current moment; playback carries on.
    func addBookmark() -> Bool {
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
        guard recorder.isRecording else { return }
        let wasStudyPause = player.quiz.prompt != nil
        guard let recording = recorder.stop(), let current = player.currentChapter else {
            if wasStudyPause { player.skipQuizQuestion() } else { resumeAfterNote() }
            return
        }
        if !share, !wasStudyPause { resumeAfterNote() }
        do {
            let note = try notes.add(recordingAt: recording.url, duration: recording.duration,
                                     chapter: current.chapter, position: player.currentTime,
                                     handsFree: wasStudyPause, liveWords: recording.liveWords)
            if wasStudyPause {
                if let note {
                    player.answerQuiz(noteID: note.id, resume: !share)
                } else {
                    player.skipQuizQuestion()
                }
            }
            if share, let note {
                noteToShare = PendingNoteShare(
                    noteID: note.id, episodeTitle: current.chapter.displayTitle, playlistName: player.playlistName,
                    episodeURL: current.url, episodeLength: player.duration, position: note.entry.position
                )
            }
        } catch {
            errorMessage = "The note could not be saved in the folder. \(error.localizedDescription)"
        }
    }

    /// "Try again" (button or spoken): a soft tone, then the mic records a new take; the old one is gone.
    private func retryNote() {
        guard recorder.isRecording else { return }
        Task {
            QuizChime.shared.play()  // the old take, with the chime in it, is thrown away
            do {
                try await recorder.restart(after: .milliseconds(700))  // the new one starts after the chime
            } catch {
                errorMessage = error.localizedDescription
                if player.quiz.prompt != nil, player.quizMode.opensMic { skipQuestion() } else { resumeAfterNote() }
            }
        }
    }

    private func cancelNote() {
        recorder.cancel()
        resumeAfterNote()
    }

    // MARK: Recall

    /// Hands-free: the mic opens by itself, just after the chime.
    private func openMicHandsFree() {
        guard let promptID = player.quiz.prompt?.id else { return }
        func stillWanted() -> Bool {
            playerWasOpen && player.quiz.prompt?.id == promptID && player.quizMode.opensMic && !recorder.isRecording
        }
        guard stillWanted() else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            // The first pause can come before the voice-command models are on the phone: say "one
            // moment", wait for them, then chime again so it's clear when to speak.
            guard stillWanted() else { return }
            if VoiceCommandModels.shared.isDownloading {
                await VoiceCommandModels.shared.waitIfDownloading { stillWanted() }
                guard stillWanted() else { return }
                QuizChime.shared.play()
                try? await Task.sleep(for: .milliseconds(700))
            }
            if stillWanted() { startNote() }
        }
    }

    /// Nothing said, or "skip" said: drop the recording and play on after a soft tone, as Skip does.
    private func skipQuestion() {
        recorder.cancel()
        QuizChime.shared.play()
        player.skipQuizQuestion()
    }

    /// A press on the AirPods while answering ends the pause: saves what was said, or, hands-free with
    /// nothing said yet, skips (as "skip" does). It used to always save, an empty note included.
    private func finishAnswer() -> Bool {
        guard recorder.isRecording, player.quiz.prompt != nil else { return false }
        if recorder.isHandsFree, !recorder.heardSpeech { skipQuestion() } else { saveNote() }
        return true
    }

    /// Next on the headphones while answering: drops the recording and plays on.
    private func skipAnswer() -> Bool {
        guard recorder.isRecording, player.quiz.prompt != nil else { return false }
        skipQuestion()
        return true
    }

    private func resumeAfterNote() {
        if wasPlayingBeforeNote { player.play() }
    }

}
