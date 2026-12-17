import PlayerCore
import SwiftUI

/// "Add a podcast": search Apple's podcast directory by name, or paste a link (Apple Podcasts,
/// RSS feed, the show's website or an MP3), then pick episodes to download into a playlist.
struct AddPodcastView: View {
    /// What was typed or pasted in the library's search, looked up as soon as this opens.
    var initialQuery = ""
    /// The playlist to add episodes to, when opened from its Edit screen; nil makes a new playlist.
    var target: PodcastTarget?
    /// Called with the folder the episodes were saved in, once the download is done.
    let onAdded: (URL) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [PodcastSearchResult] = []
    @State private var searchedFor = ""
    @State private var isWorking = false
    @State private var loadingShowID: Int?
    @State private var message: String?
    @State private var openFeed: LoadedFeed?
    @State private var lookup: Task<Void, Never>?
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Theme.inkSubtle)
                            .accessibilityHidden(true)
                        TextField("Podcast name or link", text: $query)
                            .foregroundStyle(Theme.ink)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.webSearch)
                            .submitLabel(.search)
                            .focused($isFieldFocused)
                            .onSubmit { go() }
                            .accessibilityIdentifier("podcast-query")
                        if isWorking {
                            ProgressView()
                        } else if query.isEmpty {
                            PasteButton(payloadType: String.self) { strings in
                                guard let text = strings.first else { return }
                                Task { @MainActor in
                                    query = text
                                    go()
                                }
                            }
                            .labelStyle(.iconOnly)
                            .buttonBorderShape(.capsule)
                            .tint(Theme.accent)
                        } else {
                            Button("Clear", systemImage: "xmark.circle.fill") {
                                query = ""
                                results = []
                                message = nil
                            }
                            .labelStyle(.iconOnly)
                            .foregroundStyle(Theme.inkSubtle)
                            .buttonStyle(.plain)
                        }
                    }
                } footer: {
                    if let message {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(Theme.inkMuted)
                            .padding(.top, 4)
                    }
                }
                .listRowBackground(Theme.panel)

                if !results.isEmpty {
                    Section("Podcasts") {
                        ForEach(results) { show in
                            Button { open(show) } label: {
                                ShowRow(show: show, isLoading: loadingShowID == show.id)
                            }
                            .disabled(loadingShowID != nil)
                        }
                    }
                    .listRowBackground(Theme.panel)
                } else if !searchedFor.isEmpty, !isWorking, message == nil {
                    Section {
                        Text("No podcasts found for “\(searchedFor)”. Check the spelling, or paste a link to the show.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSubtle)
                    }
                    .listRowBackground(Theme.panel)
                }

                if results.isEmpty, searchedFor.isEmpty {
                    Section {
                        Hint(icon: "magnifyingglass", text: "Search by the podcast's name.")
                        Hint(icon: "link",
                             text: "Or paste a link: Apple Podcasts, the show's website, its RSS feed or an MP3.")
                        Hint(icon: "captions.bubble",
                             text: "Episodes download into a playlist, with transcripts when the podcast has them.")
                        Hint(icon: "nosign",
                             text: "Spotify, YouTube and Audible keep their episodes in their own apps, so they can't be added.")
                    } header: {
                        Text("Find a podcast")
                    }
                    .listRowBackground(Theme.panel)
                }
            }
            .scrollContentBackground(.hidden)
            .background { Theme.background }
            .navigationTitle("Add a podcast")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                .sharedBackgroundVisibility(.hidden)
            }
            .navigationDestination(item: $openFeed) { loaded in
                EpisodePickerView(feed: loaded.feed, target: target, onAdded: onAdded)
            }
            .task {
                guard query.isEmpty else { return }
                query = initialQuery
                if initialQuery.isEmpty { isFieldFocused = true } else { go() }
            }
            .onChange(of: query) { _, newValue in
                // A pasted link goes straight to its episodes; a name is searched as you type.
                if newValue.contains("://") { return }
                if case .search(let term) = PodcastLink.classify(newValue), term.count >= 3 {
                    search(term, after: .milliseconds(450))
                }
            }
        }
        .tint(Theme.accent)
    }

    /// Searches a name, or follows a link to its episodes.
    private func go() {
        let link = PodcastLink.classify(query)
        switch link {
        case .empty:
            return
        case .search(let term):
            search(term, after: .zero)
        default:
            run {
                let feed = try await PodcastClient.resolve(link)
                openFeed = LoadedFeed(feed: feed)
            }
        }
    }

    private func search(_ term: String, after delay: Duration) {
        run {
            try await Task.sleep(for: delay)
            let found = try await PodcastClient.search(term)
            results = found
            searchedFor = term
        }
    }

    private func open(_ show: PodcastSearchResult) {
        loadingShowID = show.id
        run {
            defer { loadingShowID = nil }
            let feed = try await PodcastClient.feed(for: show)
            openFeed = LoadedFeed(feed: feed)
        }
    }

    /// Runs one lookup at a time; a newer one replaces the last.
    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        lookup?.cancel()
        message = nil
        lookup = Task {
            isWorking = true
            defer { if !Task.isCancelled { isWorking = false } }
            do {
                try await work()
            } catch is CancellationError {
                return
            } catch let error as URLError where error.code == .cancelled {
                return
            } catch let error as URLError where error.code == .notConnectedToInternet {
                message = "You're offline. Connect to the internet to find and download podcasts."
            } catch {
                message = error.localizedDescription
            }
        }
    }
}

/// A feed loaded for the episode picker; navigation needs something Hashable.
private struct LoadedFeed: Identifiable, Hashable {
    let id = UUID()
    let feed: PodcastFeed

    static func == (lhs: LoadedFeed, rhs: LoadedFeed) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// One show in the search results.
private struct ShowRow: View {
    let show: PodcastSearchResult
    let isLoading: Bool

    var body: some View {
        HStack(spacing: 12) {
            PodcastArtwork(url: show.artworkURL, size: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(show.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(Theme.inkSubtle)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if isLoading {
                ProgressView()
            } else {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.inkSubtle)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
    }

    private var caption: String {
        let count = show.episodeCount.map { $0 == 1 ? "1 episode" : "\($0) episodes" }
        return [show.author, count].compactMap { $0 }.joined(separator: " · ")
    }
}

private struct Hint: View {
    let icon: String
    let text: String

    var body: some View {
        Label {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Theme.inkMuted)
        } icon: {
            Image(systemName: icon)
                .foregroundStyle(Theme.accent)
        }
    }
}

/// A show's artwork, or a quiet placeholder while it loads or when there is none.
struct PodcastArtwork: View {
    let url: URL?
    let size: CGFloat

    var body: some View {
        AsyncImage(url: url) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            ZStack {
                Theme.track
                Image(systemName: "waveform")
                    .foregroundStyle(Theme.inkSubtle)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size > 60 ? 14 : 10))
        .overlay(RoundedRectangle(cornerRadius: size > 60 ? 14 : 10).strokeBorder(Theme.hairline, lineWidth: 1))
        .accessibilityHidden(true)
    }
}
