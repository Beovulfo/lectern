import Foundation
import Testing
@testable import PlayerCore

@Suite("Study pause lifecycle")
struct QuizPauseProgressTests {
    private let topics = [
        EpisodeMarker(title: "First", start: 0),
        EpisodeMarker(title: "Second", start: 7),
        EpisodeMarker(title: "Third", start: 14)
    ]

    @Test(arguments: [QuizMode.notesHandsFree, .handsFree])
    func savingDoesNotReopenTheSamePause(mode: QuizMode) throws {
        var session = QuizSession(mode: mode)
        let index = try #require(Quiz.topicEnded(from: 6.8, to: 7.2, in: topics, duration: 20))
        #expect({ session.pauseProgress.claim(index, in: topics, at: 7.2) }())
        session.prompt = .init(chapterID: "episode", topicIndex: index, title: "First", isLast: false)
        session.answer(noteID: "first")
        #expect(session.prompt == nil)
        #expect({ session.pauseProgress.takeResumeFloor() == 7.2 }())
        // AVPlayer reports a stale position on resume, followed by another crossing.
        for _ in 0..<10 {
            let repeated = try #require(Quiz.topicEnded(from: 6.9, to: 7.4, in: topics, duration: 20))
            #expect({ !session.pauseProgress.claim(repeated, in: topics, at: 7.4) }())
        }
        let next = try #require(Quiz.topicEnded(from: 13.8, to: 14.2, in: topics, duration: 20))
        #expect({ session.pauseProgress.claim(next, in: topics, at: 14.2) }())
    }

    @Test func skipAndRetryDoNotRearmTheBoundary() {
        var session = QuizSession(mode: .notesHandsFree)
        #expect({ session.pauseProgress.claim(0, in: topics, at: 7.1) }())
        session.prompt = .init(chapterID: "episode", topicIndex: 0, title: "First", isLast: false)
        #expect({ !session.pauseProgress.claim(0, in: topics, at: 7.2) }(), "retry stays in the same pause")
        session.prompt = nil  // skip
        #expect({ !session.pauseProgress.claim(0, in: topics, at: 7.3) }())
        #expect({ session.pauseProgress.takeResumeFloor() == 7.1 }())
        #expect({ session.pauseProgress.takeResumeFloor() == nil }())
        #expect({ session.pauseProgress.claim(1, in: topics, at: 14.1) }())
    }

    @Test func episodeEndNotificationAndPeriodicTickShareTheSamePause() {
        var progress = QuizPauseProgress()
        #expect({ progress.claim(2, in: topics, at: 19.1) }())
        #expect(progress.hasAskedEpisodeEnd)
        #expect({ !progress.claim(2, in: topics, at: 20) }())
        #expect({ !progress.claim(2, in: topics, at: 19.2) }())
        // Same state for an episode with no topic file.
        let single = [EpisodeMarker(title: "Episode", start: 0)]
        #expect({ !progress.claim(0, in: single, at: 20) }())
        progress = QuizPauseProgress()  // next episode or fresh playback pass
        #expect({ progress.claim(0, in: single, at: 19.1) }())
    }

    @Test func deliberateRewindRearmsOnlyFuturePauses() {
        var progress = QuizPauseProgress()
        #expect({ progress.claim(0, in: topics, at: 7.2) }())
        #expect({ progress.claim(1, in: topics, at: 14.2) }())
        #expect({ progress.claim(2, in: topics, at: 19.2) }())
        progress.clearResumeFloor()
        progress.rewind(to: 10, duration: 20)
        #expect({ progress.takeResumeFloor() == nil }())
        #expect({ !progress.claim(0, in: topics, at: 7.3) }())
        #expect({ progress.claim(1, in: topics, at: 14.3) }())
        #expect({ progress.claim(2, in: topics, at: 19.3) }())
        progress.rewind(to: 0, duration: 20)
        #expect({ progress.claim(0, in: topics, at: 7.4) }())
    }

    @Test func replayedPromptHasItsOwnIdentity() {
        let first = QuizSession.Prompt(chapterID: "episode", topicIndex: 0, title: "First", isLast: false)
        let replay = QuizSession.Prompt(chapterID: "episode", topicIndex: 0, title: "First", isLast: false)
        #expect(first.id != replay.id, "a delayed recording callback must not match a new pause")
    }
}
