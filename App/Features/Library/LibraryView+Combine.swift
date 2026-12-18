import PlayerCore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The library's toolbar and combining playlists.
extension LibraryView {
    @ToolbarContentBuilder var mainToolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Appearance", systemImage: "paintpalette") { showsAppearance = true }
        }
        .sharedBackgroundVisibility(.hidden)
        // Plain buttons and navigationDestination: a NavigationLink in the toolbar
        // sometimes ignores taps next to navigationDestination(item:).
        // Plain glyphs with no Liquid Glass, like every toolbar in the app, and two items with a
        // spacer, not one ToolbarItemGroup: a group lights up as one when either is tapped.
        ToolbarItem(placement: .topBarTrailing) {
            Button("Listening stats", systemImage: "chart.line.uptrend.xyaxis") { showsStats = true }
        }
        .sharedBackgroundVisibility(.hidden)
        ToolbarSpacer(.fixed, placement: .topBarTrailing)
        ToolbarItem(placement: .topBarTrailing) {
            Menu("Add", systemImage: "plus") {
                if Self.isOnMac {
                    Button("Folder", systemImage: "folder.badge.plus") { pick([.folder]) }
                    Button("Audio files", systemImage: "music.note") { pick([.audio, .audiovisualContent]) }
                } else {
                    Button("Folders or files", systemImage: "folder.badge.plus") { pick(Self.folderOrAudio) }
                }
                Button("Podcast or link", systemImage: "antenna.radiowaves.left.and.right") { findPodcast("") }
                if playlists.count > 1 {
                    Divider()
                    Button("Combine playlists", systemImage: "rectangle.stack.badge.plus") { isSelecting = true }
                }
            }
        }
        .sharedBackgroundVisibility(.hidden)
    }

    /// Lectern running on a Mac ("Designed for iPhone"), where the Files picker is the Mac's open panel.
    static var isOnMac: Bool { ProcessInfo.processInfo.isiOSAppOnMac }

    /// Opens the add picker for these kinds of items.
    func pick(_ types: [UTType]) {
        pickerTypes = types
        isPickingFolder = true
    }

    /// A playlist dropped on another, or "Combine with…": the target first. From the menu, with no
    /// other playlist named yet, Select mode starts with this one ticked.
    func combine(_ target: PlaylistRecord, with other: PersistentIdentifier) {
        guard other != target.persistentModelID, let dragged = playlists.first(where: { $0.persistentModelID == other })
        else {
            selection = [target.persistentModelID]
            isSelecting = true
            return
        }
        combineRequest = CombineRequest(playlists: [target, dragged])
    }

    /// Keeps the player on the same episode when the playlist it had open was combined.
    func didCombine(_ combined: PlaylistRecord, _ parts: [(name: String, rename: PlaylistCombiner.Rename)]) {
        guard !player.chapters.isEmpty, let loaded = parts.first(where: { $0.name == player.playlistName }) else { return }
        let wasPlaying = player.isPlaying
        let position = player.currentTime
        let newID = player.currentChapter.flatMap { loaded.rename($0.id) }
        do {
            let folders = try combined.openFolders()
            let chapters = try combined.arrangedChapters(in: folders)
            folders.stopAccessing()
            let index = newID.flatMap { id in chapters.firstIndex { $0.chapter.id == id } } ?? combined.currentChapterIndex
            combined.currentChapterIndex = index
            try load(combined, at: index, position: newID == nil ? 0 : position)
            if wasPlaying { player.play() }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
