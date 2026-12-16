import Foundation
import PlayerCore

extension AudioPlayer {
    /// Plays only these topics of the current episode, in order, then pauses.
    func playTopics(_ indices: [Int]) {
        topicRun = TopicStudy.run(of: indices, in: markers, duration: duration)
        guard let first = topicRun.first else { return }
        seek(to: first.lowerBound)
        play()
    }

    func stopTopicRun() { topicRun = [] }

    /// On each tick while playing: reports a topic heard to its end, and moves through a topic run.
    func followTopics(from before: TimeInterval) {
        if let index = TopicStudy.finished(from: before, to: currentTime, in: markers, duration: duration),
           let current = currentChapter {
            NotificationCenter.default.post(name: .topicCovered, object: self, userInfo: [
                ChapterListenedKey.playlist: playlistName,
                ChapterListenedKey.chapterID: TopicStudy.key(chapterID: current.id, topic: markers[index]),
            ])
        }
        switch TopicStudy.step(in: topicRun, at: currentTime) {
        case .carryOn: break
        case .jump(let target): seek(to: target)
        case .finished:
            topicRun = []
            pause()
        }
    }
}

extension Notification.Name {
    /// Posted by `AudioPlayer` when a topic plays to its end. `userInfo` as for `chapterListened`,
    /// with the topic's key (`TopicStudy.key`) under `chapterID`.
    static let topicCovered = Notification.Name("LecternTopicCovered")
}
