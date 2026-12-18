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
            // Ask for the mic now, not at the first pause with the phone in a pocket.
            if newValue.opensMic, AVAudioApplication.shared.recordPermission == .undetermined {
                Task {
                    _ = await AVAudioApplication.requestRecordPermission()
                    if isPlaying { startHandsFreeMic() }
                }
            }
            if newValue.opensMic, isPlaying { startHandsFreeMic() }
            // The speech models for the voice commands, fetched now, not at a pause in a pocket.
            if newValue.opensMic { Task { await VoiceCommandModels.shared.prepare() } }
            if !newValue.opensMic { stopHandsFreeMic() }
        }
    }

    /// The mode and the answers kept from earlier launches.
    nonisolated static func savedQuiz() -> QuizSession {
        let defaults = UserDefaults.standard
        let saved = QuizMode(rawValue: defaults.string(forKey: QuizMode.storageKey) ?? "") ?? .off
        // Recall and Lectern mode are always hands-free now; a tap mode kept from before becomes hands-free.
        return QuizSession(mode: QuizMode(kind: saved.kind, handsFree: true),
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
        guard quizMode != .off, quiz.prompt == nil, currentChapter != nil,
              case let points = pauseMarkers,
              let index = Quiz.topicEnded(from: before, to: currentTime, in: points, duration: duration)
        else { return }
        guard quiz.pauseProgress.claim(index, in: points, at: currentTime) else { return }
        // Playback has already crossed the boundary. Do not seek back to it, and do not
        // apply the normal resume rewind after an automatic recording pause.
        pauseForStudy()
        ask(index, of: points)
    }

    /// Asks after a topic: the card, the chime and a haptic. Playback is already paused.
    private func ask(_ index: Int, of points: [EpisodeMarker]) {
        guard let current = currentChapter else { return }
        let isLastTopic = index == points.count - 1
        quiz.prompt = .init(chapterID: current.id, topicIndex: index, title: points[index].title,
                            isLast: isLastTopic && (quizMode.kind == .quiz || listeningEndsHere))
        quiz.showsResults = false
        QuizChime.shared.play()
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    /// Called when the episode plays to its end. The last pause comes a second before the end, but
    /// the time is checked only twice a second, so at 1.5x or 2x it can land a few milliseconds before
    /// the end, or be missed: the episode ended and the next one started over the pause, the note
    /// being recorded and the Send card. Now the end waits while a pause is open, and asks the last
    /// pause itself if it was missed. The next episode starts when the pause is done (see `play`).
    func holdsForPauseAtEnd() -> Bool {
        guard quizMode != .off, currentChapter != nil else { return false }
        if quiz.prompt == nil {
            let points = pauseMarkers
            guard quiz.pauseProgress.claim(points.count - 1, in: points, at: currentTime) else { return false }
            pauseForStudy()
            ask(points.count - 1, of: points)
        } else {
            pauseForStudy()
        }
        quiz.waitsAtEnd = true
        return true
    }

    /// Playing on from an episode held at its end: the next episode, or the end of listening.
    func finishHeldEpisode() {
        quiz.waitsAtEnd = false
        endQuizPause()
        advanceAfterEnd()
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
    func answerQuiz(noteID: String, resume: Bool = true) {
        guard quiz.prompt != nil else { return }
        quiz.answer(noteID: noteID)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        if resume, !quiz.showsResults { play() }
    }
}

// MARK: Hands-free mic

extension AudioPlayer {
    /// Puts the audio session back into long-form spoken playback (also after recording a voice note).
    /// Not while the hands-free mic runs: it needs the record category.
    static func configurePlaybackSession() {
        guard !HandsFreeMic.shared.isRunning else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, policy: .longFormAudio)
    }

    /// How long playback may stay paused, outside a pause for speaking, before the mic stops.
    static let micIdleLimit: Duration = .seconds(10 * 60)

    /// With hands-free on, starts the mic as playback starts, so the pauses can record with the phone
    /// locked (see `HandsFreeMic`). Does nothing if iOS refuses (in the background): the pause then
    /// plays on as before.
    func startHandsFreeMic() {
        micIdleCheck?.cancel()
        guard quizMode.opensMic, AVAudioApplication.shared.recordPermission == .granted else { return }
        Task { await VoiceCommandModels.shared.prepare() }
        do {
            _ = try HandsFreeMic.shared.start()
        } catch {
            Self.configurePlaybackSession()  // the record category without a mic would only cost audio quality
        }
    }

    /// Stops the mic and goes back to plain playback, unless a recording is using it.
    func stopHandsFreeMic() {
        micIdleCheck?.cancel()
        guard !HandsFreeMic.shared.isCapturing else { return }
        HandsFreeMic.shared.stop()
        Self.configurePlaybackSession()
    }

    /// After a pause: if playback is still paused after a while, stop the mic so it isn't left on
    /// (and the orange dot with it) when the person has stopped listening. Not while it records.
    func stopHandsFreeMicWhenIdle() {
        micIdleCheck?.cancel()
        guard HandsFreeMic.shared.isRunning else { return }
        micIdleCheck = Task { [weak self] in
            try? await Task.sleep(for: Self.micIdleLimit)
            guard !Task.isCancelled, let self, !isPlaying else { return }
            stopHandsFreeMic()
        }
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
