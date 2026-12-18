import SwiftUI
import UIKit

/// The artwork picker opened by tapping the artwork in the player. The choice is saved with the
/// playlist and shown at once; files in the folder are never changed.
struct PlayerArtworkSheet: View {
    let playlist: PlaylistRecord
    let onChange: (PlaylistArtwork) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var artwork: PlaylistArtwork = .automatic
    @State private var folderCover: UIImage?

    var body: some View {
        NavigationStack {
            ArtworkPickerView(selection: $artwork, folderCover: folderCover)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                            .keyboardShortcut(.cancelAction)
                    }
                }
        }
        .onAppear {
            artwork = playlist.artwork
            if let folders = try? playlist.openFolders() {
                folderCover = ArtworkImages.cover(in: folders.primary)
                folders.stopAccessing()
            }
        }
        .onChange(of: artwork) {
            guard artwork != playlist.artwork else { return }
            playlist.artwork = artwork
            try? modelContext.save()
            onChange(artwork)
        }
    }
}
