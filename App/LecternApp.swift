import SwiftData
import SwiftUI

@main
struct LecternApp: App {
    @State private var player = AudioPlayer()
    @State private var notes = NotesStore()
    @State private var nowPlaying: NowPlayingController?
    @State private var tracker: ListeningTracker?
    @State private var extras = ExtrasStore()
    @State private var sync: PositionSync?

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
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
                .task {
                    if nowPlaying == nil {
                        nowPlaying = NowPlayingController(player: player)
                    }
                    if tracker == nil {
                        tracker = ListeningTracker(player: player, context: container.mainContext)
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
    }
}
