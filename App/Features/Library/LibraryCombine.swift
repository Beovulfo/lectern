import CoreTransferable
import SwiftData
import SwiftUI
import UIKit

/// A playlist being dragged onto another in the library, to combine them.
struct PlaylistDrag: Transferable {
    let id: PersistentIdentifier

    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: \.encoded, importing: { text in
            guard let data = Data(base64Encoded: text),
                  let id = try? JSONDecoder().decode(PersistentIdentifier.self, from: data)
            else { throw CocoaError(.coderReadCorrupt) }
            return PlaylistDrag(id: id)
        })
    }

    private var encoded: String { (try? JSONEncoder().encode(id))?.base64EncodedString() ?? "" }
}

/// Playlists about to be combined, the first one first.
struct CombineRequest: Identifiable {
    let id = UUID()
    let playlists: [PlaylistRecord]
}

/// Combining playlists in the library: Select mode with a Combine button, the naming sheet, and the
/// combine itself. Dragging one playlist onto another opens the same sheet.
struct LibraryCombining: ViewModifier {
    @Environment(\.modelContext) private var modelContext
    let playlists: [PlaylistRecord]
    @Binding var isSelecting: Bool
    @Binding var selection: Set<PersistentIdentifier>
    @Binding var request: CombineRequest?
    /// The combined playlist, and each part's name before and how its chapter ids changed.
    let didCombine: (PlaylistRecord, [(name: String, rename: PlaylistCombiner.Rename)]) -> Void

    func body(content: Content) -> some View {
        content
            .environment(\.editMode, .constant(isSelecting ? .active : .inactive))
            .animation(.snappy, value: isSelecting)
            .toolbar {
                if isSelecting {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Cancel") { endSelecting() }
                    }
                    .sharedBackgroundVisibility(.hidden)
                    ToolbarItem(placement: .bottomBar) {
                        Button {
                            let picked = playlists.filter { selection.contains($0.persistentModelID) }
                            request = CombineRequest(playlists: picked)
                        } label: {
                            Text(selection.count < 2 ? "Select 2 or more to combine" : "Combine \(selection.count) playlists")
                                .font(.subheadline.weight(.semibold))
                        }
                        .disabled(selection.count < 2)
                        .tint(Theme.accent)
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
            }
            .sheet(item: $request) { request in
                CombineSheet(playlists: request.playlists) { name in combine(request.playlists, name: name) }
                    .presentationDetents([.medium, .large])
            }
    }

    private func endSelecting() {
        selection = []
        isSelecting = false
    }

    private func combine(_ parts: [PlaylistRecord], name: String) {
        guard let target = parts.first, parts.count > 1 else { return }
        let names = parts.map(\.name)
        let renames = PlaylistCombiner.combine(target, with: Array(parts.dropFirst()), name: name, in: modelContext)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        request = nil
        endSelecting()
        didCombine(target, Array(zip(names, renames)).map { (name: $0.0, rename: $0.1) })
    }
}

/// Names the combined playlist and says what will happen, before anything changes.
private struct CombineSheet: View {
    let playlists: [PlaylistRecord]
    let combine: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @FocusState private var isNameFocused: Bool

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Playlist name", text: $name)
                        .foregroundStyle(Theme.ink)
                        .submitLabel(.done)
                        .focused($isNameFocused)
                        .onSubmit(done)
                } header: {
                    Text("Name")
                }
                .listRowBackground(Theme.panel)

                Section {
                    ForEach(Array(sections.enumerated()), id: \.offset) { index, section in
                        Label {
                            Text(section)
                                .foregroundStyle(Theme.ink)
                        } icon: {
                            Text("\(index + 1)")
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(Theme.canvas)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(Theme.accent))
                        }
                    }
                } header: {
                    Text("Sections, in this order")
                } footer: {
                    Text("Each plays as a section of one playlist, with everything you've listened to, flagged "
                         + "and noted. No files are moved. To undo it, choose Split in the playlist's Edit screen.")
                }
                .listRowBackground(Theme.panel)
            }
            .scrollContentBackground(.hidden)
            .background { Theme.background }
            .navigationTitle("Combine playlists")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                .sharedBackgroundVisibility(.hidden)
                ToolbarItem(placement: .confirmationAction) {
                    Button("Combine", action: done)
                        .fontWeight(.semibold)
                        .disabled(trimmedName.isEmpty)
                }
                .sharedBackgroundVisibility(.hidden)
            }
            .onAppear {
                name = playlists.first?.name ?? ""
                isNameFocused = true
            }
        }
        .tint(Theme.accent)
    }

    /// A combined playlist brings its own sections along.
    private var sections: [String] {
        playlists.flatMap { $0.isCombined ? $0.sourceKeys : [$0.name] }
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    private func done() {
        guard !trimmedName.isEmpty else { return }
        combine(trimmedName)
    }
}
