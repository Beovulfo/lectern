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
    @State private var showsClip = false
    @State private var recorder = VoiceNoteRecorder()
    @State private var wasPlayingBeforeNote = false
    @State private var errorMessage: String?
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

            if player.chapters.count > 1 {
                ChapterStrip(count: player.chapters.count, current: player.navigator.currentIndex)
                    .padding(.top, 14)
            }

            // The transcript (or the waves) gets its own card, so it never runs into the title.
            // Waves and the scrub bar follow the time twice a second; with the screen locked or
            // the app in the background nobody sees them, so they stop to save battery.
            Group {
                if scenePhase != .background { WaveformView(player: player) } else { Color.clear }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, minHeight: 200, maxHeight: .infinity)
            .background { StageCardBackground() }
            .padding(.top, 16)

            Group {
                if scenePhase != .background { ProgressSlider(player: player, marks: chapterMarks) } else { Color.clear }
            }
                .padding(.top, 18)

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
            // Fixed-size controls: past this size the skip labels truncate. VoiceOver still reads them in full.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(.top, 14)

            if !bookmarkSpots.isEmpty { bookmarkJumps.padding(.top, 14) }

            actionDock
                .padding(.top, 16)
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
            ChapterListView(playlist: playlist) { player.play($0, in: playlist) }
        }
        .sheet(isPresented: $showsNotes) {
            VoiceNotesView()
        }
        .sheet(isPresented: .constant(recorder.isRecording)) {
            RecordingSheet(
                recorder: recorder,
                chapterTitle: player.currentChapter?.chapter.displayTitle ?? "",
                onDone: { saveNote() },
                onShare: { saveNote(share: true) },
                onCancel: cancelNote
            )
        }
        .noteSharing($noteToShare)
        .alert("Voice note", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .onAppear {
            playerWasOpen = true
            QuickActions.shared.addBookmark = { addBookmark() }
        }
        .onChange(of: QuickActions.shared.recordNoteRequested, initial: true) {
            guard QuickActions.shared.recordNoteRequested else { return }
            QuickActions.shared.recordNoteRequested = false
            if !recorder.isRecording { startNote() }
        }
        .onChange(of: player.navigator.currentIndex) { savePosition() }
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
        }
    }

    /// The study actions, always one tap away: chapters, bookmark, a voice note in the middle,
    /// a clip to share and the notes. Five equal columns so the record button sits in the centre.
    private var actionDock: some View {
        HStack(alignment: .center, spacing: 0) {
            dockButton("Chapters", systemImage: "list.bullet") { showsChapters = true }
            dockButton("Bookmark", spoken: "Bookmark this moment", systemImage: "bookmark.fill",
                       tint: Theme.accent) { _ = addBookmark() }
                .symbolEffect(.bounce, value: bookmarkCount)
                .sensoryFeedback(.success, trigger: bookmarkCount)
                .disabled(player.currentChapter == nil)
            Button { startNote() } label: {
                Image(systemName: "mic.fill")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Theme.canvas)
                    .frame(width: 60, height: 60)
                    .background(Circle().fill(Theme.accent))
                    .overlay(Circle().strokeBorder(Theme.signal.opacity(0.9), lineWidth: 2).padding(-4))
                    .shadow(color: Theme.accent.opacity(0.35), radius: 12, y: 4)
            }
            .accessibilityLabel("Record a note")
            .frame(maxWidth: .infinity)
            .disabled(player.currentChapter == nil)
            dockButton("Clip", spoken: "Share a clip", systemImage: "waveform.badge.plus",
                       tint: Theme.accent) { showsClip = true }
                .disabled(player.currentChapter == nil)
            dockButton("Notes", systemImage: "text.bubble") { showsNotes = true }
        }
        .padding(.vertical, 8)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Theme.panel)
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Theme.hairline))
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// An icon over a short label; `spoken` is the longer name VoiceOver and the UI tests use.
    private func dockButton(_ title: String, spoken: String? = nil, systemImage: String,
                            tint: Color? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(tint ?? Theme.inkMuted)
                    .frame(height: 26)
                Text(title)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Theme.inkSubtle)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(spoken ?? title)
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

    /// "Chapter 3 of 12", with the subfolder in front when the chapter is in one, and
    /// "3 left" while playing only what's left or what's flagged.
    private var chapterCaption: String {
        var caption = "Chapter \(player.navigator.currentIndex + 1) of \(player.chapters.count)"
        if let section = player.currentChapter?.chapter.sectionTitle { caption = "\(section) · \(caption)" }
        if let left = player.navigator.focusRemaining { caption += " · \(left) left" }
        return caption
    }

    private func savePosition() {
        playlist.currentChapterIndex = player.navigator.currentIndex
        playlist.positionSeconds = player.currentTime
        playlist.lastPlayedAt = .now
        playlist.chapterCount = player.chapters.count
        playlist.currentSectionTitle = player.currentChapter?.chapter.sectionTitle
        if let current = player.currentChapter {
            playlist.recordStop(chapterID: current.id, position: player.currentTime, duration: player.duration)
        }
        // Write now: when iOS closes the app in the background there is no later chance to save.
        try? modelContext.save()
    }
}

// MARK: Voice notes and bookmarks

extension PlayerView {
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

    /// With `share`, playback stays paused and the note opens in the share sheet once transcribed.
    private func saveNote(share: Bool = false) {
        guard let recording = recorder.stop(), let current = player.currentChapter else {
            resumeAfterNote()
            return
        }
        if !share { resumeAfterNote() }
        do {
            let note = try notes.add(recordingAt: recording.url, duration: recording.duration,
                                     chapter: current.chapter, position: player.currentTime)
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

    private func cancelNote() {
        recorder.cancel()
        resumeAfterNote()
    }

    private func resumeAfterNote() {
        if wasPlayingBeforeNote { player.play() }
    }

    /// This playlist's bookmarks, as chapter and position.
    private var bookmarkSpots: [BookmarkSpot] {
        notes.notes.filter(\.entry.isBookmark).compactMap { note in
            player.chapters.firstIndex { $0.id == note.chapterID }
                .map { BookmarkSpot(chapterIndex: $0, position: note.entry.position) }
        }
    }

    /// Notes and bookmarks in the current chapter, for the ticks on the progress bar.
    private var chapterMarks: [ProgressSlider.Mark] {
        let id = player.currentChapter?.id
        return notes.notes.filter { $0.chapterID == id }
            .map { ProgressSlider.Mark(position: $0.entry.position, isBookmark: $0.entry.isBookmark) }
    }

    /// Previous and next bookmark, shown once the playlist has bookmarks.
    private var bookmarkJumps: some View {
        HStack(spacing: 18) {
            Button("Previous bookmark", systemImage: "chevron.backward") { jumpToBookmark(next: false) }
                .disabled(BookmarkNavigation.previous(before: currentSpot, in: bookmarkSpots) == nil)
            Image(systemName: "bookmark.fill")
                .font(.caption)
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            Button("Next bookmark", systemImage: "chevron.forward") { jumpToBookmark(next: true) }
                .disabled(BookmarkNavigation.next(after: currentSpot, in: bookmarkSpots) == nil)
        }
        .labelStyle(.iconOnly)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Theme.inkMuted)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Capsule().strokeBorder(Theme.hairline))
    }

    private var currentSpot: BookmarkSpot {
        BookmarkSpot(chapterIndex: player.navigator.currentIndex, position: player.currentTime)
    }

    private func jumpToBookmark(next: Bool) {
        let target = next
            ? BookmarkNavigation.next(after: currentSpot, in: bookmarkSpots)
            : BookmarkNavigation.previous(before: currentSpot, in: bookmarkSpots)
        guard let target else { return }
        if target.chapterIndex == player.navigator.currentIndex {
            player.seek(to: target.position)
        } else {
            _ = player.jump(toChapterID: player.chapters[target.chapterIndex].id, at: target.position)
        }
    }
}

/// The transcript card: a panel washed with the palette's brand colour from the top, with a hairline edge.
private struct StageCardBackground: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        shape
            .fill(LinearGradient(colors: [Theme.deep.opacity(0.30), Theme.panel.opacity(0.85)],
                                 startPoint: .top, endPoint: .bottom))
            .overlay(shape.strokeBorder(LinearGradient(colors: [Theme.deep.opacity(0.7), Theme.hairline],
                                                       startPoint: .top, endPoint: .bottom), lineWidth: 1))
    }
}
