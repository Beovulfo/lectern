import PlayerCore
import SwiftUI
import UIKit

/// Several folders (or files) picked at once in Files, waiting for the user to confirm.
struct BatchAddRequest: Identifiable {
    let id = UUID()
    let urls: [URL]
    /// Paths of every folder already in the library, combined playlists' folders included.
    let existingPaths: Set<String>
    /// The library's playlist names, to keep new names unique.
    let existingNames: [String]
    /// The folder picked in Files when the rows are its subfolders ("Courses" holding a folder per course).
    /// Its access is held while the sheet is open, since the subfolders are only reachable through it.
    var parent: URL?
}

/// What the sheet confirmed.
struct BatchChoice {
    var picks: [BatchPick]
    /// The merged playlist's name, when the picks are merged into one.
    var mergedName: String?
    /// Merged, with every subfolder of `parent` that has audio: add the parent itself as one playlist
    /// with its subfolders as sections, under a single bookmark.
    var wholeParent: URL?
}

/// One picked folder or file the user confirmed, ready to become a playlist.
struct BatchPick {
    let url: URL
    let isFolder: Bool
    /// Its name in the library, or its section's name when merged; already unique.
    let name: String
    let episodes: Int
}

/// Says what adding several folders will do before anything changes: "6 playlists will be created",
/// one row per folder with its episode count, and a switch to merge them into one playlist instead.
struct AddFoldersSheet: View {
    let request: BatchAddRequest
    /// The picks to add, and the merged playlist's name when they are merged into one.
    let add: (BatchChoice) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var items: [Item] = []
    @State private var isMerged = false
    @State private var mergeName = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    summaryHeader
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))

                if readyCount > 1 || isMerged {
                    mergeSection
                }

                Section {
                    ForEach($items) { $item in
                        BatchItemRow(item: item, name: name(of: item), sectionNumber: sectionNumber(of: item))
                            .contentShape(Rectangle())
                            .onTapGesture {
                                guard item.isAddable else { return }
                                UISelectionFeedbackGenerator().selectionChanged()
                                withAnimation(.snappy(duration: 0.2)) { item.isIncluded.toggle() }
                            }
                    }
                } header: {
                    Text(isMerged ? "Sections, in this order" : "Folders")
                } footer: {
                    Text(footer)
                }
                .listRowBackground(Theme.panel)
            }
            .scrollContentBackground(.hidden)
            .background { Theme.background }
            .navigationTitle("Add Folders")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                .sharedBackgroundVisibility(.hidden)
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: done)
                        .fontWeight(.semibold)
                        .disabled(!canAdd)
                }
                .sharedBackgroundVisibility(.hidden)
            }
            .task { await scan() }
        }
        .tint(Theme.accent)
    }

    // MARK: - Parts

    private var summaryHeader: some View {
        HStack(spacing: 14) {
            Image(systemName: isMerged ? "rectangle.stack.fill" : "square.stack.3d.up.fill")
                .font(.title2)
                .foregroundStyle(Theme.canvas)
                .frame(width: 48, height: 48)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.accent))
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(isScanning ? "Reading \(items.count) folders…" : BatchAdd.summary(adding: chosen.count, merged: isMerged))
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSubtle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .animation(.snappy, value: chosen.count)
        .animation(.snappy, value: isMerged)
        .accessibilityElement(children: .combine)
    }

    private var mergeSection: some View {
        Section {
            Toggle(isOn: $isMerged.animation(.snappy)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Merge into one playlist")
                        .foregroundStyle(Theme.ink)
                    Text("Each folder plays as a section of it.")
                        .font(.caption)
                        .foregroundStyle(Theme.inkSubtle)
                }
            }
            .tint(Theme.accent)
            if isMerged {
                LabeledContent("Name") {
                    TextField("Playlist name", text: $mergeName)
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(Theme.ink)
                        .submitLabel(.done)
                        .onSubmit(done)
                        .accessibilityLabel("Name of the merged playlist")
                }
                .foregroundStyle(Theme.inkSubtle)
            }
        }
        .listRowBackground(Theme.panel)
    }

    private var subtitle: String {
        if isScanning { return "Counting episodes" }
        let episodes = chosen.reduce(0) { $0 + $1.episodes }
        var parts = [episodes == 1 ? "1 episode" : "\(episodes) episodes"]
        if let parent = request.parent { parts.insert("From \(parent.lastPathComponent)", at: 0) }
        let skipped = items.count - addable.count
        if skipped > 0 { parts.append("\(skipped) skipped") }
        return parts.joined(separator: " · ")
    }

    private var footer: String {
        var text = "Folders stay where they are. Lectern only reads them."
        if addable.count > 1 { text = "Tap a folder to leave it out. " + text }
        if isMerged { text += " To undo merging later, choose Split in the playlist's Edit screen." }
        return text
    }

    // MARK: - State

    private var isScanning: Bool { items.contains { $0.status == nil } }
    private var addable: [Item] { items.filter(\.isAddable) }
    private var chosen: [Item] { addable.filter(\.isIncluded) }
    private var readyCount: Int { chosen.count }
    private var trimmedMergeName: String { mergeName.trimmingCharacters(in: .whitespaces) }
    private var canAdd: Bool { !isScanning && !chosen.isEmpty && (!isMerged || !trimmedMergeName.isEmpty) }

    /// Final names: unique against the library, or (merged) unique as sections of the new playlist.
    private var names: [UUID: String] {
        let picked = chosen
        let unique = BatchAdd.uniqueNames(picked.map(\.name), existing: isMerged ? [] : request.existingNames)
        return Dictionary(uniqueKeysWithValues: zip(picked.map(\.id), unique))
    }

    private func name(of item: Item) -> String { names[item.id] ?? item.name }

    private func sectionNumber(of item: Item) -> Int? {
        guard isMerged, item.isIncluded, item.isAddable else { return nil }
        return chosen.firstIndex { $0.id == item.id }.map { $0 + 1 }
    }

    private func done() {
        guard canAdd else { return }
        let names = names
        let picks = chosen.map { item in
            BatchPick(url: item.url, isFolder: item.isFolder, name: names[item.id] ?? item.name, episodes: item.episodes)
        }
        let merged = isMerged && picks.count > 1
        // Nothing left out but folders without audio: the parent as it is, like picking it before.
        let isWhole = merged && chosen.count == items.filter({ $0.status != .noAudio }).count
        add(BatchChoice(picks: picks, mergedName: merged ? trimmedMergeName : nil,
                        wholeParent: isWhole ? request.parent : nil))
    }

    /// Lists the picks at once, then counts each folder's episodes off the main thread.
    private func scan() async {
        guard items.isEmpty else { return }
        items = request.urls.map(Item.init)
        mergeName = BatchAdd.suggestedMergeName(parents: request.urls.map { $0.deletingLastPathComponent().lastPathComponent },
                                                names: items.map(\.name))
        let existing = request.existingPaths
        await withTaskGroup(of: (Int, BatchAdd.Status).self) { group in
            for (index, url) in request.urls.enumerated() {
                group.addTask { (index, Self.status(of: url, existing: existing)) }
            }
            for await (index, status) in group {
                withAnimation(.snappy(duration: 0.2)) { items[index].status = status }
            }
        }
    }

    private nonisolated static func status(of url: URL, existing: Set<String>) -> BatchAdd.Status {
        guard url.hasDirectoryPath else { return .ready(episodes: 1) }
        if existing.contains(url.resolvingSymlinksInPath().standardizedFileURL.path) { return .alreadyAdded }
        let didStart = url.startAccessingSecurityScopedResource()
        defer { if didStart { url.stopAccessingSecurityScopedResource() } }
        guard let chapters = try? FolderAccess.chapters(in: url) else { return .unreadable }
        return chapters.isEmpty ? .noAudio : .ready(episodes: chapters.count)
    }

    struct Item: Identifiable {
        let id = UUID()
        let url: URL
        let isFolder: Bool
        let name: String
        /// nil while its episodes are being counted.
        var status: BatchAdd.Status?
        var isIncluded = true

        init(url: URL) {
            self.url = url
            isFolder = url.hasDirectoryPath
            name = isFolder ? url.lastPathComponent : url.deletingPathExtension().lastPathComponent
        }

        var isAddable: Bool {
            if case .ready = status { return true }
            return false
        }

        var episodes: Int {
            if case .ready(let count) = status { return count }
            return 0
        }
    }
}

/// One picked folder: ticked, its name as it will appear, and how many episodes, or why it's skipped.
private struct BatchItemRow: View {
    let item: AddFoldersSheet.Item
    let name: String
    let sectionNumber: Int?

    var body: some View {
        HStack(spacing: 12) {
            marker
                .frame(width: 24)
            Image(systemName: item.isFolder ? "folder.fill" : "waveform")
                .font(.body)
                .foregroundStyle(isOn ? Theme.accent : Theme.inkSubtle)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .foregroundStyle(isOn ? Theme.ink : Theme.inkSubtle)
                    .lineLimit(1)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Theme.inkSubtle)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if item.status == nil {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(item.isAddable ? .isButton : [])
        .accessibilityValue(item.isAddable ? (item.isIncluded ? "Will be added" : "Left out") : "")
    }

    private var isOn: Bool { item.isAddable && item.isIncluded }

    @ViewBuilder private var marker: some View {
        if let sectionNumber {
            Text("\(sectionNumber)")
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(Theme.canvas)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Theme.accent))
        } else {
            Image(systemName: item.isAddable ? (item.isIncluded ? "checkmark.circle.fill" : "circle") : "minus.circle")
                .font(.title3)
                .foregroundStyle(isOn ? Theme.accent : Theme.inkSubtle)
                .contentTransition(.symbolEffect(.replace))
        }
    }

    private var detail: String {
        switch item.status {
        case nil: return "Counting episodes…"
        case .alreadyAdded: return "Already in your library"
        case .noAudio: return "No audio files, skipped"
        case .unreadable: return "Can't be read, skipped"
        case .ready(let episodes):
            let count = episodes == 1 ? "1 episode" : "\(episodes) episodes"
            if !item.isIncluded { return "\(count) · left out" }
            return name == item.name ? count : "\(count) · renamed, “\(item.name)” is taken"
        }
    }
}
