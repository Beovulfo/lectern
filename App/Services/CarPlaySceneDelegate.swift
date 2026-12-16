#if CARPLAY
import CarPlay
import SwiftData

/// CarPlay browsing: playlists, then chapters; picking one plays it and shows Now Playing.
///
/// Needs the CarPlay audio entitlement (App/Lectern.entitlements), the CARPLAY compilation condition
/// and the CarPlay scene in Info.plist, all set in project.yml.
@MainActor
final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    /// The app's player, set by LecternApp so the phone and the car control the same playback.
    static var player: AudioPlayer?
    /// The app's own library. A second container with a smaller schema on the same store would migrate it.
    static var container: ModelContainer?

    private var interfaceController: CPInterfaceController?

    func templateApplicationScene(_ scene: CPTemplateApplicationScene,
                                  didConnect interfaceController: CPInterfaceController) {
        self.interfaceController = interfaceController
        interfaceController.setRootTemplate(playlistsTemplate(), animated: false, completion: nil)
    }

    func templateApplicationScene(_ scene: CPTemplateApplicationScene,
                                  didDisconnectInterfaceController interfaceController: CPInterfaceController) {
        self.interfaceController = nil
    }

    private func playlistsTemplate() -> CPListTemplate {
        let records = (try? Self.container?.mainContext.fetch(
            FetchDescriptor<PlaylistRecord>(sortBy: [SortDescriptor(\.lastPlayedAt, order: .reverse)])
        )) ?? []
        let items = records.map { record in
            let item = CPListItem(text: record.name, detailText: record.currentSectionTitle)
            item.handler = { [weak self] _, completion in
                self?.showChapters(of: record)
                completion()
            }
            return item
        }
        return CPListTemplate(title: "Lectern", sections: [CPListSection(items: items)])
    }

    private func showChapters(of record: PlaylistRecord) {
        guard let player = Self.player,
              let folders = try? record.openFolders(),
              let chapters = try? record.arrangedChapters(in: folders) else { return }
        if player.playlistName != record.name || player.chapters.isEmpty {
            player.load(name: record.name, folders: folders, chapters: chapters,
                        startIndex: record.currentChapterIndex, position: record.positionSeconds,
                        artwork: record.artwork)
        }
        let items = player.chapters.enumerated().map { index, loaded in
            let item = CPListItem(text: loaded.chapter.displayTitle, detailText: loaded.chapter.sectionTitle)
            item.isPlaying = index == player.navigator.currentIndex
            item.handler = { [weak self] _, completion in
                player.playChapter(at: index)
                self?.interfaceController?.pushTemplate(CPNowPlayingTemplate.shared, animated: true, completion: nil)
                completion()
            }
            return item
        }
        interfaceController?.pushTemplate(CPListTemplate(title: record.name, sections: [CPListSection(items: items)]),
                                          animated: true, completion: nil)
    }
}
#endif
