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
    @Environment(\.scenePhase) private var scenePhase

    private let container: ModelContainer = {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: UITestSupport.isActive)
        do {
            return try ModelContainer(for: PlaylistRecord.self, ListeningDay.self, configurations: configuration)
        } catch {
            fatalError("Could not open the library: \(error)")
        }
    }()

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
                    if nowPlaying == nil {
                        nowPlaying = NowPlayingController(player: player)
                    }
                    if tracker == nil {
                        tracker = ListeningTracker(player: player, context: container.mainContext)
                    }
                    if progressKeeper == nil {
                        progressKeeper = ChapterProgressKeeper(player: player, context: container.mainContext)
                    }
                    #if CARPLAY
                    CarPlaySceneDelegate.player = player
                    #endif
                    await extras.start()
                    if Features.iCloudSync, extras.has(.sync), sync == nil {
                        sync = PositionSync(context: container.mainContext)
                    }
                }
        }
        .modelContainer(container)
        .onChange(of: scenePhase) { _, phase in
            // Transcribing is heavy work; it only runs while Lectern is on screen.
            if phase == .background { transcriber.stop() }
        }
    }
}
