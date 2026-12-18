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

/// "Bookmark this moment": marks the current spot in the episode without pausing, also from the lock screen.
struct BookmarkIntent: AppIntent {
    static let title: LocalizedStringResource = "Bookmark this moment"
    static let description = IntentDescription("Marks the current moment of the episode in your notes.")
    static let supportedModes: IntentModes = .background

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let addBookmark = QuickActions.shared.addBookmark, addBookmark() else {
            return .result(dialog: "Open a playlist in Lectern first.")
        }
        return .result(dialog: "Bookmarked.")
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
        AppShortcut(
            intent: BookmarkIntent(),
            phrases: ["Bookmark this in \(.applicationName)", "\(.applicationName) bookmark"],
            shortTitle: "Bookmark",
            systemImageName: "bookmark.fill"
        )
    }
}

/// Requests from outside the app's screens, such as the shortcut, waiting for the UI to act on them.
@MainActor
@Observable
final class QuickActions {
    static let shared = QuickActions()
    var recordNoteRequested = false
    /// Set by the open player: bookmarks the current moment, false when nothing is playing.
    @ObservationIgnored var addBookmark: (() -> Bool)?
    /// Set by the open player: saves the Recall answer being recorded (an AirPods press), false when none is.
    @ObservationIgnored var finishAnswer: (() -> Bool)?
    /// Set by the open player: drops the answer being recorded and plays on (headphone next).
    @ObservationIgnored var skipAnswer: (() -> Bool)?
}
