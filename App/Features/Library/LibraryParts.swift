import SwiftUI

/// One playlist in the library, with its preview and edit actions.
struct PlaylistRow: View {
    let playlist: PlaylistRecord
    let open: () -> Void
    let edit: () -> Void
    let preview: () -> Void

    var body: some View {
        Button(action: open) {
            PlaylistCard(playlist: playlist)
        }
        .listRowBackground(Theme.panel)
        .contextMenu {
            Button("Preview chapters", systemImage: "checklist", action: preview)
            Button("Edit playlist", systemImage: "list.bullet.indent", action: edit)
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
