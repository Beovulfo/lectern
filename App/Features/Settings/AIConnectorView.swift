import PlayerCore
import SwiftData
import SwiftUI
import UIKit

/// A playlist's menu › Share with AI…: connect Claude, Codex or ChatGPT to Lectern, and choose which
/// playlists it can read. Off, it explains what it does in three lines: Share All Playlists, or only
/// the one it was opened from. On, it is three short steps and a switch per playlist.
struct AIConnectorView: View {
    /// The playlist whose menu opened this screen.
    var from: PlaylistRecord?

    @Environment(ConnectorSync.self) private var sync
    @Environment(AudioPlayer.self) private var player
    @Environment(EpisodeTranscriber.self) private var transcriber
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PlaylistRecord.addedAt) private var playlists: [PlaylistRecord]
    @State private var confirmsDelete = false
    private enum Client {
        case claude, codex, chatGPT
    }

    @State private var client: Client = .claude
    @State private var copied = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            if sync.isOn {
                connectSection
                playlistsSection
                syncSection
                deleteSection
            } else {
                introSection
            }
        }
        .scrollContentBackground(.hidden)
        .background { Theme.background }
        .navigationTitle("Share with AI")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.keyboardShortcut(.cancelAction) }
            .sharedBackgroundVisibility(.hidden)
        }
        .modifier(MissingTranscriptsPrompt())
        .confirmationDialog("Turn off the AI connector?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Turn Off and Delete", role: .destructive) {
                Task { await sync.turnOffAndDelete(context: modelContext) }
            }
        } message: {
            Text("This deletes all shared data from the connector and disconnects every AI app. "
                + "Your playlists, chapters and notes on this iPhone stay as they are.")
        }
        .task {
            if sync.isOn, sync.pairingCode == nil { await sync.newPairingCode() }
        }
        .sensoryFeedback(.success, trigger: sync.isOn)
    }

    // MARK: Off

    private var introSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 16) {
                Image(systemName: "sparkles")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
                Text("Study with Claude, Codex or ChatGPT")
                    .font(.title2.bold())
                    .foregroundStyle(Theme.ink)
                VStack(alignment: .leading, spacing: 10) {
                    benefit("text.magnifyingglass", "Ask about any episode you share: it reads the transcript and your notes.")
                    benefit("list.bullet.rectangle", "Ask for chapters, and they appear in the player.")
                    benefit("wand.and.stars", "Make a new study podcast from a link or a PDF.")
                }
                Button {
                    Task { await sync.turnOn(sharing: playlists, context: modelContext) }
                } label: {
                    Group {
                        if sync.isWorking { ProgressView().tint(.black) } else { Text("Share All Playlists").font(.headline) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(.black)
                .disabled(sync.isWorking || playlists.isEmpty)
                if let from, playlists.count > 1 {
                    Button("Only “\(from.name)”") {
                        Task { await sync.turnOn(sharing: [from], context: modelContext) }
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(Theme.accent)
                    .disabled(sync.isWorking)
                }
                errorLine
            }
            .padding(.vertical, 10)
        } footer: {
            Text("Only text goes: titles, transcripts, chapters, your notes and bookmarks. It is encrypted, and deleted "
                + "24 hours after Lectern last synced. Audio never leaves. No account, no email. "
                + "You can turn any playlist off later.")
        }
        .listRowBackground(Theme.panel)
    }

    private func benefit(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).foregroundStyle(Theme.inkMuted)
        } icon: {
            Image(systemName: symbol).foregroundStyle(Theme.accent)
        }
        .font(.subheadline)
    }

    private var playlistsSection: some View {
        Section {
            if playlists.isEmpty {
                Text("Add a playlist to Lectern first.").foregroundStyle(Theme.inkSubtle)
            }
            ForEach(playlists) { playlist in
                Toggle(isOn: Binding(
                    get: { playlist.sharedWithAI },
                    set: { shared in
                        Task {
                            if shared {
                                await sync.share(playlist, context: modelContext)
                            } else {
                                await sync.unshare(playlist, context: modelContext)
                            }
                        }
                    }
                )) {
                    Text(playlist.name).foregroundStyle(Theme.ink).lineLimit(2)
                }
                .tint(Theme.accent)
                .disabled(sync.isWorking)
            }
        } header: {
            Text("Share with AI")
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                usageBar
                Text("Your AI sees only the playlists switched on here.")
            }
        }
        .listRowBackground(Theme.panel)
    }

    private var usageBar: some View {
        let fraction = min(Double(sync.usedBytes) / Double(max(sync.quotaBytes, 1)), 1)
        return VStack(alignment: .leading, spacing: 4) {
            ProgressView(value: fraction).tint(fraction > 0.9 ? .orange : Theme.accent)
            Text("\(ConnectorSync.megabytes(sync.usedBytes)) of \(ConnectorSync.megabytes(sync.quotaBytes)) used")
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private var syncSection: some View {
        Section {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    if case .working(let label) = sync.phase {
                        Text(label).foregroundStyle(Theme.ink)
                    } else if let last = sync.lastSynced {
                        Text("Synced \(last, format: .relative(presentation: .named))").foregroundStyle(Theme.ink)
                    } else {
                        Text("Not synced yet").foregroundStyle(Theme.ink)
                    }
                    Text("Lectern syncs each time you open it. Chapters your AI makes appear in the player.")
                        .font(.caption)
                        .foregroundStyle(Theme.inkSubtle)
                }
                Spacer()
                if sync.isWorking {
                    ProgressView()
                } else {
                    Button("Sync Now") { Task { await sync.syncAll(context: modelContext, player: player) } }
                        .buttonStyle(.bordered)
                }
            }
            if let notice = sync.notice {
                Label(notice, systemImage: "sparkles")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkMuted)
            }
            if let left = sync.untranscribed, !sync.isWorking {
                // Your AI can't read these yet: one tap transcribes them on this iPhone.
                Button { Task { await sync.transcribeMissing(left, transcriber: transcriber) } } label: {
                    Label(left.episodeCount == 1 ? "1 episode has no transcript. Transcribe Now"
                          : "\(left.episodeCount) episodes have no transcript. Transcribe Now",
                          systemImage: "waveform.badge.plus")
                }
                .foregroundStyle(Theme.accent)
            }
            errorLine
        }
        .listRowBackground(Theme.panel)
    }

    @ViewBuilder private var errorLine: some View {
        if let error = sync.errorMessage {
            Label(error, systemImage: "exclamationmark.triangle")
                .font(.subheadline)
                .foregroundStyle(.orange)
        }
    }

    private var deleteSection: some View {
        Section {
            Button("Turn Off and Delete", role: .destructive) { confirmsDelete = true }
                .disabled(sync.isWorking)
        }
        .listRowBackground(Theme.panel)
    }
}

/// Connecting an AI app: three short steps with the address and the pairing code.
extension AIConnectorView {
    var connectSection: some View {
        Section {
            Picker("AI app", selection: $client) {
                Text("Claude").tag(Client.claude)
                Text("Codex").tag(Client.codex)
                Text("ChatGPT").tag(Client.chatGPT)
            }
            .pickerStyle(.segmented)
            .onChange(of: client) { copied = false }
            firstStep
            VStack(alignment: .leading, spacing: 8) {
                switch client {
                case .claude: step(2, "Paste this server URL and click Connect:")
                case .codex: step(2, "Run this command and open the sign-in link:")
                case .chatGPT: step(2, "Paste this server URL, review the warning and choose Create as a plugin:")
                }
                HStack {
                    Text(connectionText)
                        .font(.footnote.monospaced())
                        .foregroundStyle(Theme.inkMuted)
                        .lineLimit(client == .codex ? nil : 1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                    Spacer(minLength: 8)
                    Button(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") {
                        UIPasteboard.general.string = connectionText
                        copied = true
                    }
                    .labelStyle(.titleAndIcon)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .sensoryFeedback(.success, trigger: copied)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                step(3, "On the Lectern page, choose whether to allow edits, enter this code and tap Connect:")
                codeRow
            }
        } header: {
            Text("Connect your AI")
        } footer: {
            Text("Do this once. Your AI stays connected; make a new code only to connect another app.")
        }
        .listRowBackground(Theme.panel)
    }

    private var connectionText: String {
        let address = sync.mcpURL.absoluteString
        return client == .codex ? "codex mcp add lectern --url \(address)" : address
    }

    @ViewBuilder
    private var firstStep: some View {
        switch client {
        case .claude:
            step(1, "Open claude.ai/customize/connectors, choose **+ Add › Add custom connector** and name it Lectern.")
        case .codex:
            step(1, "On your computer, open a terminal with the Codex CLI installed.")
        case .chatGPT:
            step(1, LocalizedStringKey("Open chatgpt.com/plugins, choose **+ › Add custom MCP server**, "
                 + "name it Lectern and select **OAuth**."))
        }
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)")
                .font(.footnote.bold())
                .foregroundStyle(.black)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Theme.accent))
            Text(text).foregroundStyle(Theme.ink)
        }
    }

    private var codeRow: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = sync.pairingCodeExpiry.map { $0.timeIntervalSince(context.date) } ?? 0
            HStack {
                if let code = sync.pairingCode, left > 0 {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(code.spaced)
                            .font(.system(size: 34, weight: .bold, design: .monospaced))
                            .foregroundStyle(Theme.ink)
                            .textSelection(.enabled)
                            .accessibilityLabel("Code \(code.code.map(String.init).joined(separator: " "))")
                        Text("Works once, for \(Self.minutes(left))")
                            .font(.caption)
                            .foregroundStyle(Theme.inkSubtle)
                            .monospacedDigit()
                    }
                } else {
                    Text(sync.pairingCode == nil ? "No code yet" : "This code has expired")
                        .foregroundStyle(Theme.inkSubtle)
                }
                Spacer()
                Button("New Code") { Task { await sync.newPairingCode() } }
                    .buttonStyle(.bordered)
                    .disabled(sync.isWorking)
            }
        }
    }

    private static func minutes(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.up))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// After sharing a playlist with episodes that have no transcript: offer to transcribe them, so
/// the AI can read every episode. Used on the Share with AI screen and in the library.
struct MissingTranscriptsPrompt: ViewModifier {
    @Environment(ConnectorSync.self) private var sync
    @Environment(EpisodeTranscriber.self) private var transcriber
    /// false while a sheet with its own prompt is open: two alerts on one state close that sheet.
    var isActive = true

    func body(content: Content) -> some View {
        // An alert, not a confirmation dialog: opened from a context menu, a dialog becomes a
        // popover on iOS 26 and hides its Not Now button.
        content.alert(
            title,
            isPresented: Binding(
                get: { isActive && sync.missingTranscripts != nil },
                set: { if !$0 { sync.missingTranscripts = nil } }
            )
        ) {
            Button("Transcribe Now") {
                guard let request = sync.missingTranscripts else { return }
                sync.missingTranscripts = nil
                Task { await sync.transcribeMissing(request, transcriber: transcriber) }
            }
            Button("Not Now", role: .cancel) { sync.missingTranscripts = nil }
        } message: {
            Text("Your AI can only read episodes with a transcript. Lectern transcribes them on this iPhone, one at a time; "
                + "long episodes take a while and use battery.")
        }
    }

    private var title: String {
        let count = sync.missingTranscripts?.episodeCount ?? 0
        return count == 1 ? "1 episode has no transcript yet" : "\(count) episodes have no transcript yet"
    }
}
