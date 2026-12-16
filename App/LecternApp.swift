import SwiftData
import SwiftUI

@main
struct LecternApp: App {
    @State private var player = AudioPlayer()
    @State private var notes = NotesStore()
    @State private var nowPlaying: NowPlayingController?
    @State private var tracker: ListeningTracker?
    @State private var progressKeeper: ChapterProgressKeeper?
    @State private var extras = ExtrasStore()
    @State private var sync: PositionSync?
    @State private var transcriber = EpisodeTranscriber()

    private let container: ModelContainer = {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: UITestSupport.isActive)
        do {
            return try ModelContainer(for: PlaylistRecord.self, ListeningDay.self, configurations: configuration)
        } catch {
            fatalError("Could not open the library: \(error)")
        }
    }()

    /// Playback and its helpers start with the app, not the phone screen: CarPlay can launch Lectern
    /// with no phone UI at all, and the car must control the same player.
    init() {
        let player = AudioPlayer()
        _player = State(initialValue: player)
        _nowPlaying = State(initialValue: NowPlayingController(player: player))
        _tracker = State(initialValue: ListeningTracker(player: player, context: container.mainContext))
        _progressKeeper = State(initialValue: ChapterProgressKeeper(player: player, context: container.mainContext))
        #if CARPLAY
        CarPlaySceneDelegate.player = player
        CarPlaySceneDelegate.container = container
        #endif
    }

    var body: some Scene {
        WindowGroup {
            LibraryView()
                .environment(player)
                .environment(notes)
                .environment(extras)
                .environment(transcriber)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
                .task {
                    await extras.start()
                    if Features.iCloudSync, extras.has(.sync), sync == nil {
                        sync = PositionSync(context: container.mainContext)
                    }
                }
        }
        .modelContainer(container)
    }
}
