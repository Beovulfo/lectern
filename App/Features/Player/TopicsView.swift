import PlayerCore
import SwiftUI

/// The study outline of the episode playing: every topic with whether it's covered or flagged,
/// and your notes and bookmarks under it. Opened from Chapters. Tap a topic to play it; swipe to flag it or tick it off.
/// Replay flagged plays only the flagged topics; Share outline sends it all as text.
/// Without topics it explains how to get them, and offers to make them with the person's AI.
struct TopicsView: View {
    let playlist: PlaylistRecord
    /// Called after a topic starts playing from here, so the screen that opened it can close too.
    var onPlayed: (() -> Void)?

    @Environment(AudioPlayer.self) private var player
    @Environment(NotesStore.self) private var notes
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var showsMaker = false
    @State private var feedback = 0

    var body: some View {
        NavigationStack {
            List {
                if !topics.isEmpty {
                    summary
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 8, trailing: 4))
                    Section {
                        ForEach(topics.indices, id: \.self) { index in
                            TopicOutlineRow(
                                index: index, topic: topics[index], isCovered: covered.contains(index),
                                isFlagged: flagged.contains(index), isCurrent: index == player.currentTopic,
                                items: itemsByTopic[index] ?? []
                            ) {
                                player.stopTopicRun()
                                player.seek(to: topics[index].start)
                                player.play()
                                played()
                            }
                            .listRowBackground(index == player.currentTopic ? Theme.accent.opacity(0.08) : Theme.panel)
                            .swipeActions(edge: .leading) {
                                Button(covered.contains(index) ? "Not covered" : "Covered",
                                       systemImage: covered.contains(index) ? "circle" : "checkmark.circle") {
                                    toggle(\.coveredTopics, index)
                                    feedback += 1
                                }
                                .tint(Theme.accent)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(flagged.contains(index) ? "Unflag" : "Flag",
                                       systemImage: flagged.contains(index) ? "flag.slash" : "flag.fill") {
                                    toggle(\.flaggedTopics, index)
                                    feedback += 1
                                }
                                .tint(Theme.signal)
                            }
                        }
                    } footer: {
                        Text("Swipe right to tick a topic off, left to flag it for review.")
                            .foregroundStyle(Theme.inkSubtle)
                    }
                }
                Section {
                    Button(topics.isEmpty ? "Make topics with your AI" : "Make new topics with your AI",
                           systemImage: "sparkles") { showsMaker = true }
                        .foregroundStyle(Theme.accent)
                        .disabled(player.currentChapter == nil)
                        .listRowBackground(Theme.panel)
                } footer: {
                    Text("Topics come from a \u{201C}.chapters.vtt\u{201D} file next to the episode, from the podcast, "
                         + "or from chapters inside the audio file.")
                        .foregroundStyle(Theme.inkSubtle)
                }
            }
            .scrollContentBackground(.hidden)
            .background { Theme.background }
            .sensoryFeedback(.success, trigger: feedback)
            .navigationTitle(player.currentChapter?.chapter.displayTitle ?? "Topics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(isPresented: $showsMaker) {
                if let current = player.currentChapter {
                    TopicMakerView(audio: current.url, episodeTitle: current.chapter.displayTitle,
                                   duration: player.duration)
                }
            }
        }
    }

    // MARK: Data

    private var topics: [EpisodeMarker] { player.markers }

    private func keys() -> [String] {
        guard let id = player.currentChapter?.id else { return [] }
        return topics.map { TopicStudy.key(chapterID: id, topic: $0) }
    }

    private var covered: Set<Int> { indices(in: playlist.coveredTopics) }
    private var flagged: Set<Int> { indices(in: playlist.flaggedTopics) }

    private func indices(in stored: [String]) -> Set<Int> {
        let stored = Set(stored)
        return Set(keys().enumerated().filter { stored.contains($0.element) }.map(\.offset))
    }

    private var chapterNotes: [NotesStore.Note] {
        let id = player.currentChapter?.id
        return notes.notes.filter { $0.chapterID == id }.sorted { $0.entry.position < $1.entry.position }
    }

    private var itemsByTopic: [Int: [NotesStore.Note]] {
        let notes = chapterNotes
        return TopicStudy.group(positions: notes.map(\.entry.position), in: topics).mapValues { $0.map { notes[$0] } }
    }

    private func toggle(_ list: ReferenceWritableKeyPath<PlaylistRecord, [String]>, _ index: Int) {
        let keys = keys()
        guard keys.indices.contains(index) else { return }
        if let found = playlist[keyPath: list].firstIndex(of: keys[index]) {
            playlist[keyPath: list].remove(at: found)
        } else {
            playlist[keyPath: list].append(keys[index])
        }
        try? modelContext.save()
    }

    private var outlineText: String {
        TopicStudy.outline(
            title: (player.currentChapter?.chapter.displayTitle ?? "", playlist.name), topics: topics,
            covered: covered, flagged: flagged,
            items: chapterNotes.map {
                .init(position: $0.entry.position, text: $0.entry.text, isBookmark: $0.entry.isBookmark)
            }
        )
    }

    // MARK: Summary

    /// "2 of 5 topics covered", a ring, the notes count, Replay flagged and Share outline.
    private var summary: some View {
        let done = covered.count, total = topics.count
        let noteCount = chapterNotes.filter { !$0.entry.isBookmark }.count
        let bookmarkCount = chapterNotes.count - noteCount
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(Theme.track, lineWidth: 5)
                    Circle()
                        .trim(from: 0, to: total > 0 ? Double(done) / Double(total) : 0)
                        .stroke(Theme.accent, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(done)/\(total)")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(Theme.ink)
                }
                .frame(width: 50, height: 50)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(done) of \(total) topics covered")
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                    Text([plural(noteCount, "note"), plural(bookmarkCount, "bookmark"),
                          flagged.isEmpty ? nil : "\(flagged.count) flagged"].compactMap { $0 }.joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSubtle)
                }
            }
            HStack(spacing: 10) {
                Button {
                    player.playTopics(flagged.sorted())
                    played()
                } label: {
                    Label("Replay flagged (\(flagged.count))", systemImage: "play.fill")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .foregroundStyle(Theme.canvas)
                .disabled(flagged.isEmpty)
                ShareLink(item: outlineText) {
                    Label("Share outline", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .tint(Theme.inkMuted)
            }
            .buttonBorderShape(.capsule)
        }
        .accessibilityElement(children: .contain)
    }

    private func played() {
        if let onPlayed { onPlayed() } else { dismiss() }
    }

    private func plural(_ count: Int, _ word: String) -> String {
        "\(count) \(word)\(count == 1 ? "" : "s")"
    }
}

/// One topic in the outline: its state, title and start, and the notes and bookmarks inside it.
private struct TopicOutlineRow: View {
    let index: Int
    let topic: EpisodeMarker
    let isCovered: Bool
    let isFlagged: Bool
    let isCurrent: Bool
    let items: [NotesStore.Note]
    let onPlay: () -> Void

    var body: some View {
        Button(action: onPlay) {
            HStack(alignment: .top, spacing: 12) {
                stateIcon
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(topic.title)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(isCurrent ? Theme.accent : Theme.ink)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        Text(Duration.seconds(topic.start), format: .time(pattern: .minuteSecond))
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(Theme.inkSubtle)
                    }
                    if isFlagged {
                        Label("Flagged to review", systemImage: "flag.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.signal)
                    }
                    ForEach(items) { note in noteLine(note) }
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Topic \(index + 1), \(topic.title)")
        .accessibilityValue([isCurrent ? "Playing now" : nil, isCovered ? "Covered" : nil,
                             isFlagged ? "Flagged" : nil].compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint("Plays this topic")
    }

    @ViewBuilder private var stateIcon: some View {
        if isCovered {
            Image(systemName: "checkmark")
                .font(.caption.weight(.heavy))
                .foregroundStyle(Theme.accent)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Theme.accent.opacity(0.18)))
        } else {
            Circle()
                .strokeBorder(isCurrent ? Theme.accent : Theme.hairline, lineWidth: 2)
                .frame(width: 24, height: 24)
        }
    }

    private func noteLine(_ note: NotesStore.Note) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: note.entry.isBookmark ? "bookmark.fill" : "mic.fill")
                .font(.caption2)
                .foregroundStyle(Theme.accent)
            Text(Duration.seconds(note.entry.position), format: .time(pattern: .minuteSecond))
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(Theme.accent)
            Text(note.entry.isBookmark ? "Bookmark" : (note.entry.text ?? "Voice note"))
                .font(.caption)
                .foregroundStyle(Theme.inkMuted)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
        }
    }
}
