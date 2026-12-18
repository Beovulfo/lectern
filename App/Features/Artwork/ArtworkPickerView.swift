import PhotosUI
import SwiftUI
import UIKit

/// Choose a playlist's artwork: the folder's own cover, the Lectern mark, a picture from Photos,
/// or one of the built-in designs. Nothing in the folder is changed or deleted.
struct ArtworkPickerView: View {
    @Binding var selection: PlaylistArtwork
    /// The cover in the playlist's folder, when it has one.
    let folderCover: UIImage?

    @State private var photoItem: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var isPickingPhoto = false

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                LazyVGrid(columns: columns, spacing: 16) {
                    option(.automatic, title: folderCover == nil ? "Folder cover (none)" : "Folder cover") {
                        PlaylistArtworkTile(image: folderCover)
                    }
                    option(.lectern, title: "Lectern") {
                        BrandTile()
                    }
                    photoOption
                }

                Text("Designs")
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                presetGrid(ArtworkPreset.all.filter { $0.glyph == nil })

                Text("Numbers")
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                presetGrid(ArtworkPreset.digits)

                Text("Shown in the player, on the lock screen and in Control Center. "
                     + "Files in the playlist's folder are never changed.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSubtle)
            }
            .padding(20)
        }
        .background { Theme.background }
        .navigationTitle("Artwork")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task { await loadPhoto(item) }
        }
    }

    private var photoOption: some View {
        Button {
            isPickingPhoto = true
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    if case .photo(let data) = selection, let image = UIImage(data: data) {
                        PlaylistArtworkTile(image: image)
                    } else {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Theme.panel)
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Theme.hairline))
                            .overlay {
                                Image(systemName: isLoadingPhoto ? "hourglass" : "photo.badge.plus")
                                    .font(.title)
                                    .foregroundStyle(Theme.accent)
                            }
                    }
                }
                .aspectRatio(1, contentMode: .fit)
                .overlay(selectionRing(isSelected: isPhoto))
                caption("Your photo", isSelected: isPhoto)
            }
        }
        .buttonStyle(.plain)
        .photosPicker(isPresented: $isPickingPhoto, selection: $photoItem, matching: .images)
        .accessibilityLabel("Choose a photo")
        .accessibilityAddTraits(isPhoto ? .isSelected : [])
    }

    private var isPhoto: Bool {
        if case .photo = selection { return true }
        return false
    }

    private func option<Tile: View>(_ artwork: PlaylistArtwork, title: String,
                                    @ViewBuilder tile: () -> Tile) -> some View {
        let isSelected = isSame(artwork, selection)
        return Button {
            selection = artwork
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            VStack(spacing: 6) {
                tile()
                    .aspectRatio(1, contentMode: .fit)
                    .overlay(selectionRing(isSelected: isSelected))
                caption(title, isSelected: isSelected)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func selectionRing(isSelected: Bool) -> some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(Theme.accent, lineWidth: isSelected ? 3 : 0)
            .padding(-4)
    }

    private func caption(_ title: String, isSelected: Bool) -> some View {
        Text(title)
            .font(.caption.weight(isSelected ? .semibold : .regular))
            .foregroundStyle(isSelected ? Theme.accent : Theme.inkSubtle)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    /// Same kind of artwork; two photos count as the same choice.
    private func isSame(_ lhs: PlaylistArtwork, _ rhs: PlaylistArtwork) -> Bool {
        switch (lhs, rhs) {
        case (.automatic, .automatic), (.lectern, .lectern), (.photo, .photo): return true
        case (.preset(let left), .preset(let right)): return left == right
        default: return false
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        isLoadingPhoto = true
        defer {
            isLoadingPhoto = false
            photoItem = nil
        }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let small = ArtworkImages.thumbnail(from: data) else { return }
        selection = .photo(small)
        UISelectionFeedbackGenerator().selectionChanged()
    }
}

extension ArtworkPickerView {
    /// Built-in designs as tiles to choose from.
    func presetGrid(_ presets: [ArtworkPreset]) -> some View {
        LazyVGrid(columns: columns, spacing: 16) {
            ForEach(presets) { preset in
                option(.preset(preset), title: preset.name) {
                    ArtworkPresetView(preset: preset)
                }
            }
        }
    }
}
