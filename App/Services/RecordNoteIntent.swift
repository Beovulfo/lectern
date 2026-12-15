import AppIntents
import Observation

/// "Record a voice note": opens Lectern on the playlist you were listening to and starts a note.
/// Shows up in Shortcuts, Spotlight and Siri, and can be put on the Action button.
struct RecordNoteIntent: AppIntent {
    static let title: LocalizedStringResource = "Record a voice note"
    static let description = IntentDescription(
        "Opens Lectern and records a voice note at the current moment of the episode."
    )
    // Recording needs the microphone, which iOS only starts for an app in the foreground.
    static let supportedModes: IntentModes = .foreground

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickActions.shared.recordNoteRequested = true
        return .result()
    }
}

struct LecternShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RecordNoteIntent(),
            phrases: ["Record a note in \(.applicationName)", "New \(.applicationName) note"],
            shortTitle: "Voice note",
            systemImageName: "mic.fill"
        )
    }
}

/// Requests from outside the app's screens, such as the shortcut, waiting for the UI to act on them.
@MainActor
@Observable
final class QuickActions {
    static let shared = QuickActions()
    var recordNoteRequested = false
}
