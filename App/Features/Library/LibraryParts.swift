import SwiftData
import SwiftUI
import UIKit

/// One playlist in the library, with its preview and edit actions. Drag it onto another to combine them.
struct PlaylistRow: View {
    let playlist: PlaylistRecord
    let open: () -> Void
    let edit: () -> Void
    let preview: () -> Void
    /// "Share with AI…": opens the AI connector for this playlist.
    let share: () -> Void
    /// Another playlist was dropped on this one.
    let combineWith: (PersistentIdentifier) -> Void
    /// "Remove from Lectern…": asks first. The menu's way to remove, for the Mac, where there's no swipe.
    let remove: () -> Void

    @State private var isTargeted = false
    @Environment(ConnectorSync.self) private var connector
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        Button(action: open) {
            PlaylistCard(playlist: playlist)
        }
        // A plain panel, so the rows join into one card; the section rounds its own corners.
        .listRowBackground(
            Theme.panel.overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.accent, lineWidth: isTargeted ? 2 : 0))
        )
        .scaleEffect(isTargeted ? 1.02 : 1)
        .animation(.snappy(duration: 0.2), value: isTargeted)
        .draggable(PlaylistDrag(id: playlist.persistentModelID)) {
            Label(playlist.name, systemImage: "music.note.list")
                .font(.headline)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.panel))
                .foregroundStyle(Theme.ink)
        }
        .dropDestination(for: PlaylistDrag.self) { items, _ in
            guard let dragged = items.first, dragged.id != playlist.persistentModelID else { return false }
            combineWith(dragged.id)
            return true
        } isTargeted: { targeted in
            if targeted && !isTargeted { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
            isTargeted = targeted
        }
        .accessibilityAction(named: "Combine with another playlist") { combineWith(playlist.persistentModelID) }
        .contextMenu {
            Button("Preview episodes", systemImage: "checklist", action: preview)
            Button("Edit playlist", systemImage: "list.bullet.indent", action: edit)
            Button("Combine with…", systemImage: "rectangle.stack.badge.plus") { combineWith(playlist.persistentModelID) }
            if Features.aiConnector {
                Divider()
                if connector.isOn {
                    // Once connected, the menu shares or stops sharing just this playlist.
                    Toggle(isOn: Binding(
                        get: { playlist.sharedWithAI },
                        set: { shared in
                            Task {
                                if shared {
                                    await connector.share(playlist, context: modelContext)
                                } else {
                                    await connector.unshare(playlist, context: modelContext)
                                }
                            }
                        }
                    )) {
                        Label("Share with AI", systemImage: "sparkles")
                    }
                    Button("AI Connector…", systemImage: "key", action: share)
                } else {
                    // The first time: the connector, with Share All Playlists and the pairing code.
                    Button("Share with AI…", systemImage: "sparkles", action: share)
                }
            }
            Divider()
            Button("Remove from Lectern…", systemImage: "trash", role: .destructive, action: remove)
        }
        .swipeActions(edge: .leading) {
            Button("Edit", systemImage: "list.bullet.indent", action: edit)
                .tint(Theme.hairline)
            Button("Preview", systemImage: "checklist", action: preview)
                .tint(Theme.accent)
        }
    }
}

extension PlaylistRow {
    /// Where a saved folder bookmark points, without starting access to it.
    static func path(of bookmark: Data) -> String? {
        var isStale = false
        return (try? URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &isStale))
            .map { $0.resolvingSymlinksInPath().standardizedFileURL.path }
    }
}

/// The app's version, under the playlists.
struct LibraryVersionFooter: View {
    var body: some View {
        Text(AppVersion.displayString)
            .font(.caption2.monospacedDigit())
            .foregroundStyle(Theme.inkSubtle)
            .frame(maxWidth: .infinity)
            .padding(.top, 12)
            .accessibilityLabel("Lectern version \(AppVersion.marketing), build \(AppVersion.build)")
    }
}

/// Shown while the library is empty.
struct LibraryWelcome: View {
    let addFolder: () -> Void
    let findPodcast: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Welcome to Lectern", systemImage: "folder.badge.plus")
        } description: {
            Text("""
            Add a folder of lectures or an audiobook from your iPhone or iCloud Drive: \
            each file becomes a chapter. Pick a folder of course folders to add each \
            course as its own playlist. A single audio file works too, or open one in Lectern \
            from Files or Mail. Or find a podcast and download its episodes.

            While you listen, tap the mic to record a note or the bookmark to mark a moment.
            """)
        } actions: {
            Button("Add folder or file", action: addFolder)
                .buttonStyle(.borderedProminent)
                .foregroundStyle(Theme.canvas)
            Button("Find a podcast", action: findPodcast)
                .foregroundStyle(Theme.accent)
        }
    }
}

/// One playlist in the library: name, where you are, and how much is listened.
struct PlaylistCard: View {
    @Environment(AudioPlayer.self) private var player
    let playlist: PlaylistRecord

    var body: some View {
        HStack(spacing: 14) {
            LibraryArtworkTile(playlist: playlist)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(playlist.name)
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                    if isLoaded {
                        // A waveform, still and muted when paused: pause bars read as a pause button.
                        Image(systemName: "waveform")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(player.isPlaying ? Theme.accent : Theme.inkMuted)
                            .symbolEffect(.variableColor.iterative, isActive: player.isPlaying)
                            .accessibilityLabel(player.isPlaying ? "Playing" : "Paused")
                    }
                }
                Text(caption)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSubtle)
                if playlist.chapterCount > 1 {
                    let listened = playlist.listenedCount
                    HStack(spacing: 10) {
                        ListenedBar(value: Double(listened), total: Double(playlist.chapterCount))
                        Text("\(listened) of \(playlist.chapterCount) listened")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(listened == playlist.chapterCount ? Theme.accent : Theme.inkSubtle)
                            .fixedSize()
                    }
                    .padding(.top, 2)
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.inkSubtle)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())  // the whole card opens the playlist, not just the text
    }

    /// This playlist is the one in the player.
    private var isLoaded: Bool {
        !player.chapters.isEmpty && player.playlistName == playlist.name
    }

    /// "Episode 2 of 3 · Part 1"; the count and section appear once the playlist has been opened.
    private var caption: String {
        if playlist.chapterCount == 1 {
            return playlist.listenedCount == 1 ? "Single episode · Listened" : "Single episode"
        }
        var text = "Episode \(playlist.currentChapterIndex + 1)"
        if playlist.chapterCount > 0 { text += " of \(playlist.chapterCount)" }
        if let section = playlist.currentSectionTitle { text += " · \(section)" }
        return text
    }
}
