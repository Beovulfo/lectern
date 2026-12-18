import AVFoundation
import XCTest

/// Hands-free voice commands end to end, with spoken recordings in place of the mic: the app's real
/// level detection and the voice commands run on them (`-uitestMicFiles`). The simulator has no speech
/// recognition, so the words the live recogniser would hear are given too (`-uitestLiveWords`); on an
/// iPhone the recogniser itself hears them. The phrases are spoken by the simulator's own voice.
final class VoiceCommandsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// "…Save." ends the note at once and keeps it.
    func testSayingSaveKeepsTheNote() throws {
        try launch(takes: ["This is my note about spacing. Save."])
        reachTheLastPause()
        let paused = Date.now
        XCTAssertTrue(app.buttons["Send My Notes to AI"].waitForExistence(timeout: 30), "the note is saved")
        // The spoken take lasts about 3 s; the 3 s quiet rule alone would end it after 6 s or more.
        XCTAssertLessThan(Date.now.timeIntervalSince(paused), 5.5, "by the word, not the 3 s wait")
    }

    /// "Skip." drops the take and plays on: at the last episode, the end card says nothing was noted.
    func testSayingSkipMovesOnWithoutANote() throws {
        try launch(takes: ["I changed my mind. Skip."])
        reachTheLastPause()
        XCTAssertTrue(app.staticTexts["All done"].waitForExistence(timeout: 20), "skipped, no note")
    }

    /// "Try again" throws the first take away; the second is saved after 3 s without talking. Toni's
    /// build 35 bug: after Try again, the second take wasn't saved.
    func testTryAgainThenTheSecondTakeIsSaved() throws {
        try launch(takes: ["No, that was wrong. Retry.", "Interleaving mixes problem types."])
        reachTheLastPause()
        XCTAssertTrue(app.buttons["Send My Notes to AI"].waitForExistence(timeout: 40), "the second take is saved")
    }

    /// Nothing said: the pause skips by itself after about 5 s, not sooner.
    func testSilenceSkipsAfterFiveSeconds() throws {
        try launch(takes: [""])
        reachTheLastPause()
        let opened = Date.now
        XCTAssertTrue(app.staticTexts["All done"].waitForExistence(timeout: 20), "skips by itself")
        XCTAssertGreaterThan(Date.now.timeIntervalSince(opened), 4, "but gives 5 s to start talking")
    }

    func testLecternKeepsLiveTextWhenFileTranscriptionIsEmpty() throws {
        try launch(takes: ["Spacing improves recall. Save."], transcript: " ")
        reachTheLastPause()
        XCTAssertTrue(app.buttons["Save and share"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Send My Notes to AI"].waitForExistence(timeout: 20))
        app.buttons["Notes"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@",
            "Spacing improves recall.")).firstMatch.waitForExistence(timeout: 5))
    }

    func testConsecutiveLecternNotesKeepDistinctLiveTranscripts() throws {
        try launch(takes: ["Spacing improves recall. Save.", "Practice strengthens memory. Save."],
                   transcript: " ", episode: "Retrieval")
        reachTheLastPause()
        let prompt = app.staticTexts["Any notes?"]
        XCTAssertTrue(prompt.waitForNonExistence(timeout: 20), "first note saved")
        XCTAssertTrue(prompt.waitForExistence(timeout: 40), "next episode pauses")
        XCTAssertTrue(app.buttons["Send My Notes to AI"].waitForExistence(timeout: 25))
        app.buttons["Notes"].tap()
        for text in ["Spacing improves recall.", "Practice strengthens memory."] {
            XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text))
                .firstMatch.waitForExistence(timeout: 5))
        }
    }

    /// Saving at an actual topic boundary must resume into the next topic, not reopen the mic
    /// at the same timestamp. Earlier tests only covered the end of an entire episode.
    func testLecternSaveResumesIntoNextTopicWithoutReopening() throws {
        try launch(takes: ["Remember this point. Save.", "Skip.", "Final point. Save."],
                   transcript: " ", episode: "Welcome")
        app.buttons["Play"].tap()
        let first = app.staticTexts["Any notes? · Hello"]
        let second = app.staticTexts["Any notes? · How it works"]
        let third = app.staticTexts["Any notes? · Next steps"]
        XCTAssertTrue(first.waitForExistence(timeout: 20), "the first topic opens a recording")
        XCTAssertTrue(first.waitForNonExistence(timeout: 20), "saving closes the first recording")
        assertResumedWithoutReopening(first)
        XCTAssertTrue(second.waitForExistence(timeout: 15), "the next recording belongs to the second topic")
        XCTAssertTrue(second.waitForNonExistence(timeout: 20), "skip closes the second recording")
        assertResumedWithoutReopening(second)
        XCTAssertTrue(third.waitForExistence(timeout: 15), "the third topic can still open a recording")
        XCTAssertTrue(third.waitForNonExistence(timeout: 20))
        // There are more episodes in the playlist, so playback must move to the next one.
        XCTAssertTrue(app.staticTexts["Part 1 · Episode 2 of 3"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 5))
    }

    private func assertResumedWithoutReopening(_ finished: XCUIElement,
                                               file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 3), "playback resumes", file: file, line: line)
        let deadline = Date.now.addingTimeInterval(2)
        while Date.now < deadline {
            XCTAssertFalse(finished.exists, "the finished topic must not reopen", file: file, line: line)
            XCTAssertTrue(app.buttons["Pause"].exists, "audio keeps playing", file: file, line: line)
            usleep(100_000)
        }
    }

    // MARK: Helpers

    /// Launches with the takes spoken into files, Lectern mode on, on the last episode.
    private func launch(takes: [String], transcript: String = "Interleaving mixes problem types.",
                        episode: String = "Review") throws {
        let files = try takes.map { $0.isEmpty ? "" : try Self.speak($0) }
        app.launchArguments = ["-uitest-sample", "-quizMode", "notesHandsFree",
                               "-playbackRate", "1.0", "-uitestTranscript", transcript,
                               "-uitestMicFiles", files.joined(separator: ","),
                               "-uitestLiveWords", takes.joined(separator: "|")]
        app.launch()
        let playlist = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'LecternSample'")).firstMatch
        XCTAssertTrue(playlist.waitForExistence(timeout: 10))
        playlist.tap()
        app.buttons["Episodes"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", episode)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        if app.buttons["Pause"].waitForExistence(timeout: 3) { app.buttons["Pause"].tap() }
    }

    /// Plays the last episode to its end pause.
    private func reachTheLastPause() {
        app.buttons["Play"].tap()
        XCTAssertTrue(app.staticTexts["Any notes?"].waitForExistence(timeout: 40), "pauses at the episode's end")
    }

    /// The phrase in the simulator's voice, written to a file the app can read.
    private static func speak(_ phrase: String) throws -> String {
        let url = URL(filePath: NSTemporaryDirectory()).appending(path: "lectern-voice-\(UUID().uuidString).caf")
        let synthesizer = AVSpeechSynthesizer()
        let done = XCTestExpectation(description: "spoken")
        var file: AVAudioFile?
        var failure: Error?
        let utterance = AVSpeechUtterance(string: phrase)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        synthesizer.write(utterance) { buffer in
            guard let pcm = buffer as? AVAudioPCMBuffer else { return }
            if pcm.frameLength == 0 {
                done.fulfill()
                return
            }
            do {
                if file == nil {
                    file = try AVAudioFile(forWriting: url, settings: pcm.format.settings,
                                           commonFormat: pcm.format.commonFormat, interleaved: pcm.format.isInterleaved)
                }
                try file?.write(from: pcm)
            } catch { failure = error }
        }
        _ = XCTWaiter.wait(for: [done], timeout: 20)
        if let failure { throw failure }
        file = nil  // closes it
        _ = synthesizer
        return url.path
    }
}
