import SwiftUI

/// In a combined playlist's Edit screen: the folders it plays, as sections, and Split to undo.
struct PlaylistSourcesSection: View {
    let keys: [String]
    let split: () -> Void

    @State private var isConfirming = false

    var body: some View {
        Section {
            ForEach(keys, id: \.self) { key in
                Label(key, systemImage: "folder")
                    .foregroundStyle(Theme.ink)
            }
            Button {
                isConfirming = true
            } label: {
                Label("Split into \(keys.count) playlists", systemImage: "square.split.2x1")
                    .foregroundStyle(Theme.accent)
            }
        } header: {
            Text("Combined from")
        } footer: {
            Text("Each folder plays as a section. Splitting gives each its own playlist again, "
                 + "with what you've listened to. No files are moved or deleted.")
        }
        .listRowBackground(Theme.panel)
        .confirmationDialog("Split into \(keys.count) playlists?", isPresented: $isConfirming,
                            titleVisibility: .visible) {
            Button("Split", action: split)
        } message: {
            Text("Unsaved changes in this screen are discarded.")
        }
    }
}
