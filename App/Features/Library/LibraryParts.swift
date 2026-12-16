import SwiftData
import SwiftUI
import UIKit

/// One playlist in the library, with its preview and edit actions. Drag it onto another to combine them.
struct PlaylistRow: View {
    let playlist: PlaylistRecord
    let open: () -> Void
    let edit: () -> Void
    let preview: () -> Void
    /// Another playlist was dropped on this one.
    let combineWith: (PersistentIdentifier) -> Void

    @State private var isTargeted = false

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
            Button("Preview chapters", systemImage: "checklist", action: preview)
            Button("Edit playlist", systemImage: "list.bullet.indent", action: edit)
            Button("Combine with…", systemImage: "rectangle.stack.badge.plus") { combineWith(playlist.persistentModelID) }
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
            each file becomes a chapter. A single audio file works too, or open one \
            in Lectern from Files or Mail. Or find a podcast and download its episodes.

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
