import AVFoundation
import PlayerCore
import UIKit

/// Recall: stops at the end of each topic, with a chime (heard in AirPods too) and a haptic, and
/// waits for an answer recorded with the dock's mic. Playing on skips the question.
extension AudioPlayer {
    /// Off, after each topic, or hands-free; remembered between launches.
    var quizMode: QuizMode {
        get { quiz.mode }
        set {
            quiz.mode = newValue
            UserDefaults.standard.set(newValue.rawValue, forKey: QuizMode.storageKey)
            if newValue == .off { endQuizPause() }
        }
    }

    /// The mode and the answers kept from earlier launches.
    nonisolated static func savedQuiz() -> QuizSession {
        let defaults = UserDefaults.standard
        return QuizSession(mode: QuizMode(rawValue: defaults.string(forKey: QuizMode.storageKey) ?? "") ?? .off,
                           answers: QuizSession.savedAnswers(from: defaults.data(forKey: QuizSession.answersStorageKey)))
    }

    /// Saves the answers whenever they change.
    func saveAnswers(changedFrom old: QuizSession) {
        guard quiz.answers != old.answers else { return }
        UserDefaults.standard.set(QuizSession.data(for: quiz.answers), forKey: QuizSession.answersStorageKey)
    }

    /// Where Recall and Lectern mode pause: after each topic, or once at the end of an episode without
    /// topics, which then counts as one topic named after the episode.
    var pauseMarkers: [EpisodeMarker] {
        QuizExport.pauseTopics(markers, episode: currentChapter?.chapter.displayTitle ?? "")
    }

    /// On each tick while playing: at the end of a topic, pause and ask. Recall shows the results after
    /// each episode; Notes keeps going through the playlist, for listening hands-free, and gathers the
    /// notes until the end (they can be sent from the menu at any time).
    func askAfterTopic(from before: TimeInterval) {
        guard quizMode != .off, quiz.prompt == nil, let current = currentChapter,
              case let points = pauseMarkers,
              let index = Quiz.topicEnded(from: before, to: currentTime, in: points, duration: duration)
        else { return }
        let end = index + 1 < points.count ? points[index + 1].start : currentTime
        pause()
        seek(to: end)  // resumes exactly at the next topic, with no rewind into this one
        quiz.prompt = .init(chapterID: current.id, topicIndex: index, title: points[index].title,
                            isLast: index == points.count - 1 && (quizMode.kind == .quiz || listeningEndsHere))
        quiz.showsResults = false
        QuizChime.shared.play()
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    /// Whether playback stops after this episode: the last one of the playlist, the last one of
    /// "Play what's left" or "Play flagged", or the sleep timer is set to the end of the episode.
    /// Lectern mode shows its results there. (Checking only the playlist's last episode missed the
    /// end of a "Play what's left" run, so the send button never came.)
    var listeningEndsHere: Bool { !navigator.hasNext || sleepTimer == .endOfChapter }

    /// Leaves the question or the results without an answer.
    func endQuizPause() {
        if quiz.prompt != nil { quiz.prompt = nil }
        if quiz.showsResults { quiz.showsResults = false }
    }

    /// Plays on without an answer; after the last topic, shows the results if anything was said in
    /// this episode, and always where listening ends, so what was said can still be sent.
    func skipQuizQuestion() {
        guard let prompt = quiz.prompt, prompt.isLast,
              listeningEndsHere || quiz.answers.contains(where: { $0.chapterID == prompt.chapterID })
        else { return play() }
        quiz.prompt = nil
        quiz.showsResults = true
    }

    /// Keeps the voice note as the answer, then plays on, or shows the results after the last topic.
    func answerQuiz(noteID: String) {
        guard quiz.prompt != nil else { return }
        quiz.answer(noteID: noteID)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        if !quiz.showsResults { play() }
    }
}

/// The short "your turn" sound, made in code and played through the current route (AirPods too).
@MainActor
final class QuizChime {
    static let shared = QuizChime()
    private lazy var sound: AVAudioPlayer? = {
        let sound = try? AVAudioPlayer(data: Quiz.chimeWAV())
        sound?.volume = 0.8
        return sound
    }()

    func play() {
        sound?.currentTime = 0
        sound?.play()
    }
}
