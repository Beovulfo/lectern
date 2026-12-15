import PlayerCore
import SwiftUI

/// Shows `content` when extras are available, otherwise a short card that opens the unlock.
/// While `extra` isn't in `Features.needingUnlock` this always shows `content`.
struct ExtrasGate<Content: View>: View {
    @Environment(ExtrasStore.self) private var extras
    let extra: Extra
    @ViewBuilder var content: () -> Content
    @State private var isShowingUnlock = false

    var body: some View {
        if extras.has(extra) {
            content()
        } else {
            ContentUnavailableView {
                Label("Part of Lectern Extras", systemImage: "sparkles")
            } description: {
                Text("Unlock once to get listening stats, clip sharing, themes and app icons.")
            } actions: {
                Button("See Extras") { isShowingUnlock = true }
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(Theme.canvas)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { Theme.background }
            .sheet(isPresented: $isShowingUnlock) { UnlockView() }
        }
    }
}

/// The one-time unlock: what it includes, the button and Restore.
struct UnlockView: View {
    @Environment(ExtrasStore.self) private var extras
    @Environment(\.dismiss) private var dismiss

    private let items: [(icon: String, title: String)] = [
        ("chart.bar", "Listening stats and streaks"),
        ("waveform.badge.plus", "Share audio clips with a note"),
        ("paintpalette", "Themes and app icons")
    ] + (Features.iCloudSync ? [("icloud", "Positions and bookmarks on all your devices")] : [])

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 24) {
                Text("Lectern Extras")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(Theme.ink)
                Text("Unlock once, keep it for good. Playback, notes and bookmarks always stay open to everyone.")
                    .foregroundStyle(Theme.inkSubtle)
                if Features.iCloudSync {
                    Text("Sync uses your own iCloud account. Lectern has no servers and keeps no copy of your data.")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSubtle)
                }
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(items, id: \.title) { item in
                        Label {
                            Text(item.title)
                        } icon: {
                            Image(systemName: item.icon).frame(width: 28)  // one column for the text
                        }
                        .foregroundStyle(Theme.inkMuted)
                    }
                }
                Spacer()
                Button {
                    Task {
                        await extras.unlock()
                        if extras.isUnlocked { dismiss() }
                    }
                } label: {
                    Text(extras.product.map { "Unlock for \($0.displayPrice)" } ?? "Unlock")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(Theme.canvas)
                .controlSize(.large)
                .disabled(extras.product == nil || extras.isWorking)
                Button("Restore purchase") {
                    Task {
                        await extras.restore()
                        if extras.isUnlocked { dismiss() }
                    }
                }
                .frame(maxWidth: .infinity)
                .disabled(extras.isWorking)
                if Features.tips { TipJarView().padding(.top, 8) }
            }
            .padding(24)
            .background { Theme.background }
            .toolbar {
                Button("Close", systemImage: "xmark") { dismiss() }
            }
            .alert("Couldn't complete", isPresented: .constant(extras.errorMessage != nil)) {
                Button("OK") { extras.errorMessage = nil }
            } message: {
                Text(extras.errorMessage ?? "")
            }
        }
    }
}
