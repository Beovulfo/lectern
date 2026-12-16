import PlayerCore
import SwiftData
import SwiftUI

/// The chapters of a playlist, grouped by subfolder, with what's listened, started and flagged.
/// Opened from the player, or from the library as a preview that plays nothing until a chapter is picked.
struct ChapterListView: View {
    let playlist: PlaylistRecord
    /// Plays the pick. The view closes itself first.
    let onPlay: (ChapterPick) -> Void

    @Environment(AudioPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var filter: ChapterFilter = .all
    /// Chapters read from the folder, when the playlist is not the one in the player.
    @State private var folderChapters: [AudioPlayer.LoadedChapter]?
    @State private var folders: PlaylistFolders?
    @State private var loadError: String?
    @State private var lengths: [String: TimeInterval] = [:]
    @State private var confirmsFreshPass = false
    @State private var showsOutline = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    if isInPlayer, filter == .all, !player.markers.isEmpty {
                        EpisodeMarkersSection(onPick: { dismiss() }, onOutline: { showsOutline = true })
                    }
                    ForEach(visibleSections, id: \.indices.lowerBound) { section in
                        Section {
                            ForEach(section.indices, id: \.self) { index in
                                row(at: index)
                            }
                        } header: {
                            if let title = section.title {
                                Label(title, systemImage: "folder")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Theme.inkSubtle)
                                    .textCase(nil)
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .background { Theme.background }
                .overlay { emptyState }
                .safeAreaInset(edge: .top, spacing: 0) { header }
                .safeAreaInset(edge: .bottom, spacing: 0) { playButton }
                .animation(.default, value: filter)
                .onAppear {
                    if isInPlayer { proxy.scrollTo(player.navigator.currentIndex, anchor: .center) }
                }
            }
            .sheet(isPresented: $showsOutline) {
                TopicsView(playlist: playlist) {
                    showsOutline = false
                    dismiss()
                }
            }
            .task { await loadChapters() }
            .onDisappear { folders?.stopAccessing() }
            .navigationTitle("Chapters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { moreMenu }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog("Start a fresh pass?", isPresented: $confirmsFreshPass, titleVisibility: .visible) {
                Button("Mark all unlistened", role: .destructive, action: markAllUnlistened)
            } message: {
                Text("Every chapter is marked unlistened and starts from the beginning. Flags stay.")
            }
        }
    }

    // MARK: Data

    /// Whether this playlist is the one loaded in the player: then rows show what is playing.
    private var isInPlayer: Bool { player.playlistName == playlist.name && !player.chapters.isEmpty }

    private var items: [AudioPlayer.LoadedChapter] { isInPlayer ? player.chapters : folderChapters ?? [] }

    private var currentIndex: Int? { isInPlayer ? player.navigator.currentIndex : nil }

    /// Sections with only the chapters the filter shows; empty sections are left out.
    private var visibleSections: [ChapterSection] {
        let listened = Set(playlist.finishedChapterIDs)
        let flagged = Set(playlist.flaggedChapterIDs)
        return ChapterList.sections(of: items.map(\.chapter)).flatMap { section in
            // Keep runs of shown chapters together, so the ids of the ranges stay unique.
            var runs: [ChapterSection] = []
            var start: Int?
            for index in section.indices {
                let id = items[index].id
                let shows = switch filter {
                case .all: true
                case .toListen: !listened.contains(id)
                case .flagged: flagged.contains(id)
                }
                if shows, start == nil { start = index }
                if !shows, let first = start {
                    runs.append(ChapterSection(title: section.title, indices: first..<index))
                    start = nil
                }
            }
            if let first = start {
                runs.append(ChapterSection(title: section.title, indices: first..<section.indices.upperBound))
            }
            // One header per subfolder: later runs of the same section go without a title.
            return runs.enumerated().map { offset, run in
                offset == 0 ? run : ChapterSection(title: nil, indices: run.indices)
            }
        }
    }

    private var listenedCount: Int {
        ChapterProgress.listenedCount(of: items.map(\.id), listened: Set(playlist.finishedChapterIDs))
    }

    private var focusQueue: [Int] {
        ChapterProgress.queue(chapterIDs: items.map(\.id), listened: Set(playlist.finishedChapterIDs),
                              flagged: Set(playlist.flaggedChapterIDs), focus: playFocus)
    }

    /// "Play flagged" on the Flagged tab, "Play what's left" everywhere else.
    private var playFocus: PlayFocus { filter == .flagged ? .flagged : .unlistened }
}

extension ChapterListView {
    // MARK: Header and footer

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !items.isEmpty {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(listenedCount) of \(items.count) listened")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .contentTransition(.numericText())
                    Spacer()
                    Text(playlist.name)
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSubtle)
                        .lineLimit(1)
                }
                ListenedBar(value: Double(listenedCount), total: Double(items.count))
                    .accessibilityHidden(true)
            }
            Picker("Show", selection: $filter) {
                ForEach(ChapterFilter.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background { Theme.canvas.opacity(0.92) }
        .animation(.default, value: listenedCount)
    }

    @ViewBuilder private var playButton: some View {
        if isInPlayer, player.navigator.focus != nil {
            Button("Play every chapter", systemImage: "list.bullet") { player.endFocus() }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 20)
                .frame(height: 48)
                .background(Capsule().strokeBorder(Theme.hairline))
                .padding(.vertical, 10)
                .accessibilityHint("Stops playing only what's left; playback carries on from here.")
        } else if !focusQueue.isEmpty, !(filter == .all && listenedCount == 0) {
            // With nothing listened yet, "what's left" is the whole playlist: the button would add nothing.
            Button {
                play(.focus(playFocus))
            } label: {
                Label(playFocus == .flagged ? "Play flagged · \(focusQueue.count)"
                      : "Play what's left · \(focusQueue.count)", systemImage: "play.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.canvas)
                    .padding(.horizontal, 22)
                    .frame(height: 48)
                    .background(Capsule().fill(Theme.accent))
            }
            .padding(.vertical, 10)
        }
    }

    @ViewBuilder private var emptyState: some View {
        if let loadError {
            ContentUnavailableView("Can't open the folder", systemImage: "folder.badge.questionmark",
                                   description: Text(loadError))
        } else if folderChapters == nil, !isInPlayer {
            ProgressView()
        } else if visibleSections.isEmpty, !items.isEmpty {
            switch filter {
            case .all: EmptyView()
            case .toListen:
                ContentUnavailableView("All listened", systemImage: "checkmark.circle",
                                       description: Text("Every chapter in this playlist is done."))
            case .flagged:
                ContentUnavailableView("Nothing flagged", systemImage: "flag",
                                       description: Text("Swipe left on a chapter to flag it for review."))
            }
        }
    }

    private var moreMenu: some View {
        Menu {
            Button("Mark all listened", systemImage: "checkmark.circle") {
                playlist.markAllListened(items.map(\.id))
                save()
            }
            .disabled(listenedCount == items.count)
            Button("Mark all unlistened", systemImage: "arrow.counterclockwise") { confirmsFreshPass = true }
                .disabled(listenedCount == 0 && playlist.chapterPositions.isEmpty)
            if !playlist.flaggedChapterIDs.isEmpty {
                Button("Clear flags", systemImage: "flag.slash") {
                    playlist.flaggedChapterIDs = []
                    save()
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("More")
        .disabled(items.isEmpty)
    }

    // MARK: Rows

    private func row(at index: Int) -> some View {
        let item = items[index]
        return ChapterRow(
            title: item.chapter.displayTitle,
            status: playlist.status(of: item.id),
            isCurrent: index == currentIndex,
            isFlagged: playlist.isFlagged(item.id),
            length: lengths[item.id],
            onPlay: { play(.chapter(id: item.id)) },
            onToggleListened: { toggleListened(item.id) },
            onToggleFlag: { toggleFlag(item.id) }
        )
        .id(index)
    }

    // MARK: Actions

    private func play(_ pick: ChapterPick) {
        dismiss()
        onPlay(pick)
    }

    private func toggleListened(_ id: String) {
        if playlist.isListened(id) {
            // The player first: leaving the old position must not record it again.
            if isInPlayer { player.restartIfCurrent(id) }
            playlist.markUnlistened(id)
        } else {
            playlist.markListened(id)
        }
        save()
    }

    private func toggleFlag(_ id: String) {
        playlist.setFlagged(!playlist.isFlagged(id), id)
        save()
    }

    private func markAllUnlistened() {
        if isInPlayer { player.startFreshPass() }
        playlist.markAllUnlistened()
        save()
    }

    private func save() {
        try? modelContext.save()
    }

    // MARK: Loading

    /// Reads the folder for a preview, then each chapter's length (cached for later visits).
    private func loadChapters() async {
        if !isInPlayer, folderChapters == nil {
            do {
                let opened = try playlist.openFolders()
                folders = opened
                folderChapters = try playlist.arrangedChapters(in: opened)
                    .map { AudioPlayer.LoadedChapter(chapter: $0.chapter, url: $0.url) }
            } catch {
                loadError = error.localizedDescription
                return
            }
        }
        for item in items where lengths[item.id] == nil {
            if let length = await ChapterLengths.length(of: item.url) { lengths[item.id] = length }
        }
    }
}
