import SwiftData
import SwiftUI

@main
struct LecternApp: App {
    @State private var player = AudioPlayer()
    @State private var nowPlaying: NowPlayingController?

    var body: some Scene {
        WindowGroup {
            LibraryView()
                .environment(player)
                .task {
                    if nowPlaying == nil {
                        nowPlaying = NowPlayingController(player: player)
                    }
                }
        }
        .modelContainer(for: PlaylistRecord.self)
    }
}
