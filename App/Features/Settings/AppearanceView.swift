import PlayerCore
import SwiftUI
import UIKit

/// Pick the app's colour palette and its home screen icon.
struct AppearanceView: View {
    private let store = PaletteStore.shared
    @AppStorage(AutoTranscribeSetting.key) private var autoTranscribe = true
    @AppStorage(TranscriptLanguageSetting.key) private var transcriptLanguage = ""
    @State private var iconName = UIApplication.shared.alternateIconName
    @State private var errorMessage: String?

    var body: some View {
        List {
            Section("Theme") {
                ForEach(Palette.all) { palette in
                    Button {
                        store.palette = palette
                    } label: {
                        HStack(spacing: 14) {
                            swatch(palette)
                            Text(palette.name).foregroundStyle(Theme.ink)
                            Spacer()
                            if palette == store.palette {
                                Image(systemName: "checkmark").foregroundStyle(Theme.accent)
                            }
                        }
                    }
                    .accessibilityAddTraits(palette == store.palette ? .isSelected : [])
                }
            }
            .listRowBackground(Theme.panel)

            // An iPhone app on a Mac can't change its Dock icon (supportsAlternateIcons is false there),
            // so the choice is only offered where it works.
            if Self.canChangeIcon {
                Section("App icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                        ForEach(AppIconOption.all) { option in
                            Button { setIcon(option) } label: { iconTile(option) }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(option.name) icon")
                                .accessibilityAddTraits(option.iconName == iconName ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 8)
                }
                .listRowBackground(Theme.panel)
            }

            Section {
                Toggle("Transcribe short episodes", isOn: $autoTranscribe)
                    .foregroundStyle(Theme.ink)
                    .tint(Theme.accent)
                languageRow
            } header: {
                Text("Transcripts")
            } footer: {
                Text("Episodes under 20 minutes without a transcript file are transcribed on this iPhone while "
                    + "they play, once. Longer ones wait for you to tap Transcribe. To redo a transcript, "
                    + "touch and hold it in the player. Voice notes always find their language on their own.")
            }
            .listRowBackground(Theme.panel)

            if Features.tips {
                Section { TipJarView().padding(.vertical, 8) }
                    .listRowBackground(Theme.panel)
            }
        }
        .scrollContentBackground(.hidden)
        .background { Theme.background }
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: store.palette.id)
        .alert("Couldn't change the icon", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    /// The language episodes are transcribed in.
    private var languageRow: some View {
        NavigationLink {
            TranscriptLanguagePicker(selection: $transcriptLanguage)
        } label: {
            LabeledContent("Language",
                           value: TranscriptLanguageSetting.label(for: TranscriptLanguage(stored: transcriptLanguage)))
                .foregroundStyle(Theme.ink)
        }
    }

    private func swatch(_ palette: Palette) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(LinearGradient(colors: [palette.glow, palette.canvas], startPoint: .top, endPoint: .bottom))
            Circle().fill(palette.accent).frame(width: 10, height: 10)
        }
        .frame(width: 36, height: 36)
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.hairline))
    }

    private func iconTile(_ option: AppIconOption) -> some View {
        let selected = option.iconName == iconName
        return VStack(spacing: 6) {
            Image(option.preview)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(selected ? Theme.accent : Theme.hairline, lineWidth: selected ? 2.5 : 1)
                )
            Text(option.name)
                .font(.caption2)
                .foregroundStyle(selected ? Theme.ink : Theme.inkSubtle)
        }
    }

    private static var canChangeIcon: Bool {
        UIApplication.shared.supportsAlternateIcons && !ProcessInfo.processInfo.isiOSAppOnMac
    }

    private func setIcon(_ option: AppIconOption) {
        guard UIApplication.shared.supportsAlternateIcons, option.iconName != iconName else { return }
        Task {
            do {
                try await UIApplication.shared.setAlternateIconName(option.iconName)
                iconName = option.iconName
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
