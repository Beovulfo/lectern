import AVFoundation
import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// The playlist's voice notes and bookmarks, newest first. Tap one to jump to that moment; play it back; swipe to delete.
struct VoiceNotesView: View {
    @Environment(AudioPlayer.self) private var player
    @Environment(NotesStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var notePlayer: AVAudioPlayer?
    @State private var playingNoteID: String?
    @State private var clipNote: NotesStore.Note?
    @State private var onlyBookmarks = false

    private var shownNotes: [NotesStore.Note] {
        onlyBookmarks ? store.notes.filter(\.entry.isBookmark) : store.notes
    }

    var body: some View {
        NavigationStack {
            List {
                Picker("Show", selection: $onlyBookmarks) {
                    Text("All").tag(false)
                    Text("Bookmarks").tag(true)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                ForEach(shownNotes) { note in
                    row(note)
                        .listRowBackground(Theme.panel)
                        .contextMenu {
                            if !note.entry.isBookmark, !note.entry.isTranscribing {
                                Button("Retry transcription", systemImage: "text.bubble") { store.transcribe(note) }
                            }
                            Button("Share a clip from here", systemImage: "waveform.badge.plus") { clipNote = note }
                        }
                }
                .onDelete { offsets in
                    let current = shownNotes
                    for index in offsets { delete(current[index]) }
                }
            }
            .scrollContentBackground(.hidden)
            .background { Theme.background }
            .overlay {
                if shownNotes.isEmpty {
                    ContentUnavailableView(
                        onlyBookmarks ? "No bookmarks yet" : "No notes yet",
                        systemImage: onlyBookmarks ? "bookmark" : "mic",
                        description: Text(
                            "Tap the microphone while listening to record a thought, or the bookmark to mark a moment. "
                                + "Notes are saved in the playlist folder, next to each episode."
                        )
                    )
                    .foregroundStyle(Theme.inkSubtle)
                }
            }
            .navigationTitle("Notes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ShareLink(
                        item: NotesFile(name: "\(player.playlistName) notes",
                                        markdown: store.exportMarkdown(playlist: player.playlistName)),
                        preview: SharePreview("\(player.playlistName) notes")
                    ) {
                        Label("Share notes", systemImage: "square.and.arrow.up")
                    }
                    .disabled(store.notes.isEmpty)
                }
                .sharedBackgroundVisibility(.hidden)
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                .sharedBackgroundVisibility(.hidden)
            }
            .onDisappear { notePlayer?.stop() }
            .sheet(item: $clipNote) { note in
                ExtrasGate(extra: .clips) {
                    ShareClipFromNoteView(chapterID: note.chapterID, position: note.entry.position)
                }
            }
        }
    }

    private func row(_ note: NotesStore.Note) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Button {
                if player.jump(toChapterID: note.chapterID, at: note.entry.position) { dismiss() }
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(Duration.seconds(note.entry.position), format: .time(pattern: .minuteSecond))
                            .monospacedDigit()
                            .foregroundStyle(Theme.accent)
                        Text(note.chapterTitle)
                            .foregroundStyle(Theme.inkSubtle)
                            .lineLimit(1)
                    }
                    .font(.footnote.weight(.semibold))

                    if let text = note.entry.text {
                        Text(text)
                            .foregroundStyle(Theme.ink)
                    } else {
                        Text(note.entry.isBookmark ? "Bookmark" : note.entry.isTranscribing
                             ? "Transcribing…" : "Audio only · Hold to retry transcription")
                            .italic()
                            .foregroundStyle(Theme.inkMuted)
                    }

                    Text(note.entry.createdAt, format: .dateTime.day().month().hour().minute())
                        .font(.caption)
                        .foregroundStyle(Theme.inkSubtle)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Jumps to this moment in the episode")

            if note.entry.isBookmark {
                Button {
                    delete(note)
                } label: {
                    Image(systemName: "bookmark.slash")
                        .font(.title3)
                        .foregroundStyle(Theme.inkSubtle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove bookmark")
            } else {
                playButton(note)
            }
        }
        .padding(.vertical, 4)
    }

    private func playButton(_ note: NotesStore.Note) -> some View {
        Button {
            togglePlayback(note)
        } label: {
            Image(systemName: playingNoteID == note.id ? "stop.circle.fill" : "play.circle.fill")
                .font(.title2)
                .foregroundStyle(Theme.accent)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(playingNoteID == note.id ? "Stop note" : "Play note")
    }

    private func togglePlayback(_ note: NotesStore.Note) {
        notePlayer?.stop()
        if playingNoteID == note.id {
            playingNoteID = nil
            return
        }
        player.pause()
        notePlayer = store.audioURL(for: note).flatMap { try? AVAudioPlayer(contentsOf: $0) }
        notePlayer?.play()
        playingNoteID = notePlayer == nil ? nil : note.id
    }

    private func delete(_ note: NotesStore.Note) {
        if playingNoteID == note.id {
            notePlayer?.stop()
            playingNoteID = nil
        }
        store.delete(note)
    }
}

/// The shared notes: a Markdown file for Files, Mail and AirDrop, and plain text for apps that take text.
private struct NotesFile: Transferable {
    let name: String
    let markdown: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: UTType("net.daringfireball.markdown") ?? .plainText) { file in
            let url = URL.temporaryDirectory.appending(path: "\(file.name).md")
            try file.markdown.write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
        ProxyRepresentation(exporting: \.markdown)
    }
}

