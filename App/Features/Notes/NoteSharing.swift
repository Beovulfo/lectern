import PlayerCore
import SwiftUI
import UIKit

/// A voice note just saved with "Save and share", waiting for its transcript.
struct PendingNoteShare: Equatable {
    let noteID: String
    let episodeTitle: String
    let playlistName: String
    let episodeURL: URL
    let episodeLength: TimeInterval
    let position: TimeInterval
}

extension View {
    /// Shares a just-saved voice note once it is transcribed: the recording plus a message with
    /// the episode, the moment, the passage before it and the note, ready for an AI chat app.
    func noteSharing(_ pending: Binding<PendingNoteShare?>) -> some View {
        modifier(NoteSharing(pending: pending))
    }
}

private struct NoteSharing: ViewModifier {
    @Binding var pending: PendingNoteShare?
    @Environment(NotesStore.self) private var notes

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if pending != nil {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Preparing your note…").font(.footnote)
                    }
                    .foregroundStyle(Theme.inkMuted)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Theme.panel))
                    .transition(.opacity)
                }
            }
            .task(id: pending?.noteID) {
                guard let share = pending else { return }
                // The recording sheet must finish closing first, or UIKit refuses to show the share sheet.
                try? await Task.sleep(for: .milliseconds(600))
                // The transcript usually takes a second or two; after 20 s the recording goes alone.
                for _ in 0..<40 where note(share.noteID)?.entry.isTranscribing == true {
                    try? await Task.sleep(for: .milliseconds(500))
                }
                let note = note(share.noteID)
                let message = NoteShare.message(
                    note: note?.entry.text, episodeTitle: share.episodeTitle, playlistName: share.playlistName,
                    position: share.position, passage: passage(before: share)
                )
                var items: [Any] = [message]
                if let note, let audio = notes.audioURL(for: note) { items.append(audio) }
                pending = nil
                present(items)
            }
    }

    private func note(_ id: String) -> NotesStore.Note? {
        notes.notes.first { $0.id == id }
    }

    /// The last 30 seconds before the note, from the episode's transcript file, if it has one.
    private func passage(before share: PendingNoteShare) -> String? {
        for url in ClipTranscript.sidecarURLs(forEpisodeAt: share.episodeURL) {
            guard let contents = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let range = ClipRange(endingAt: share.position, episodeLength: share.episodeLength)
            return ClipTranscript.text(of: TranscriptParser.parse(contents), in: range)
        }
        return nil
    }

    /// The system share sheet, presented from UIKit at full height so share extensions behave.
    private func present(_ items: [Any]) {
        let scene = UIApplication.shared.connectedScenes
            .first { $0.activationState == .foregroundActive } as? UIWindowScene
        guard var top = scene?.keyWindow?.rootViewController else { return }
        while let next = top.presentedViewController { top = next }
        top.present(UIActivityViewController(activityItems: items, applicationActivities: nil), animated: true)
    }
}
