import PlayerCore
import SwiftUI

/// Chooses the language episodes are transcribed in: English, Automatic, or any language
/// the iPhone can transcribe on the device.
struct TranscriptLanguagePicker: View {
    @Binding var selection: String
    @State private var languages: [Locale] = []
    @State private var loaded = false

    var body: some View {
        List {
            Section {
                row(.english)
                row(.automatic)
            } footer: {
                Text("Automatic listens to the first seconds of each episode in your iPhone's languages "
                    + "and keeps the one it understands best. It can guess wrong on intros with music.")
            }
            .listRowBackground(Theme.panel)

            Section("All languages") {
                if !loaded {
                    ProgressView().frame(maxWidth: .infinity)
                } else if languages.isEmpty {
                    Text("The list of languages couldn't be loaded. Check the connection and come back.")
                        .foregroundStyle(Theme.inkSubtle)
                }
                ForEach(languages.filter { $0.language.languageCode?.identifier != "en" }, id: \.identifier) { locale in
                    row(.fixed(locale.identifier))
                }
            }
            .listRowBackground(Theme.panel)
        }
        .scrollContentBackground(.hidden)
        .background { Theme.background }
        .navigationTitle("Transcript Language")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            languages = await SpeechLanguage.supportedLanguages()
            loaded = true
        }
    }

    private func row(_ language: TranscriptLanguage) -> some View {
        let selected = TranscriptLanguage(stored: selection) == language
        return Button {
            selection = language.stored
        } label: {
            HStack {
                Text(TranscriptLanguageSetting.label(for: language)).foregroundStyle(Theme.ink)
                Spacer()
                if selected { Image(systemName: "checkmark").foregroundStyle(Theme.accent) }
            }
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
