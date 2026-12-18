import XCTest

/// Recall end to end: answer one topic, skip the rest, and get the button that sends the answer to an AI.
/// The simulator's mic records silence, so the app is told what the answer "said".
final class QuizUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitest-sample", "-quizMode", "off", "-uitestTranscript", "Lectern pauses after each topic."]
        app.launch()
    }

    func testAnswerThenSkipToTheEndOffersTheAICheck() {
        let playlist = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'LecternSample'")).firstMatch
        XCTAssertTrue(playlist.waitForExistence(timeout: 10))
        playlist.tap()
        app.buttons["Pause after chapters"].tap()
        app.buttons["Recall"].tap()
        app.buttons["Play"].tap()

        XCTAssertTrue(app.staticTexts["Your turn"].waitForExistence(timeout: 15), "stops after the first topic")
        // Hands-free: the mic opens by itself. (The voice-command hint needs live recognition, which the
        // simulator's mic can't drive, so it isn't checked here.)
        let save = app.buttons["Save answer"]
        XCTAssertTrue(waitAllowingMicrophone(for: save), "records the answer by itself")
        save.tap()

        XCTAssertTrue(app.staticTexts["How it works"].waitForExistence(timeout: 15), "asks after the second topic")
        app.tapSkip()
        XCTAssertTrue(app.staticTexts["Next steps"].waitForExistence(timeout: 15), "and after the last one")
        app.tapSkip()

        let check = app.buttons["Evaluate My Answers with AI"]
        XCTAssertTrue(check.waitForExistence(timeout: 10), "skipping the last topic still shows the results")
        XCTAssertTrue(app.buttons["Play"].exists, "and playback waits")
    }

    /// Lectern mode at 2x: the pause at the end of an episode holds it there. The next episode used
    /// to start over the pause when the episode reached its end first.
    func testLecternModeHoldsTheEpisodeEndUntilThePauseIsDone() {
        openChapter("Retrieval", lectern: true)
        app.buttons["Playback speed"].tap()
        app.buttons["2x"].tap()
        app.buttons["Play"].tap()
        XCTAssertTrue(app.staticTexts["Any notes?"].waitForExistence(timeout: 20), "pauses at the episode's end")
        sleep(2)  // hands-free skips by itself after 5 s of silence, so look before that
        XCTAssertTrue(app.staticTexts["Any notes?"].exists, "the pause stays")
        XCTAssertTrue(app.staticTexts["Part 1 · Episode 2 of 3"].exists, "and the next episode waits")
        app.tapSkip()
        XCTAssertTrue(app.staticTexts["Part 1 · Episode 3 of 3"].waitForExistence(timeout: 5), "Skip moves on")
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 5), "and plays")
    }

    /// Lectern mode, last episode: a note at its end pause brings Send My Notes to AI.
    func testLecternModeNoteAtTheLastEpisodesEndOffersSendToAI() {
        openChapter("Review", lectern: true)
        app.buttons["Play"].tap()
        XCTAssertTrue(app.staticTexts["Any notes?"].waitForExistence(timeout: 30), "pauses at the episode's end")
        let save = app.buttons["Save note"]
        XCTAssertTrue(waitAllowingMicrophone(for: save), "records the note by itself")
        save.tap()
        XCTAssertTrue(app.buttons["Send My Notes to AI"].waitForExistence(timeout: 15), "the end card can send")
        app.buttons["Pause after chapters"].tap()
        XCTAssertTrue(app.buttons["Send My Notes to AI"].waitForExistence(timeout: 5), "and so can the menu")
    }

    /// Lectern mode: Try again throws the first take away, and the second take is saved (Toni,
    /// build 35: after Try again, the new recording wasn't saved).
    func testTryAgainThenSaveKeepsTheSecondTake() {
        openChapter("Review", lectern: true)
        app.buttons["Play"].tap()
        XCTAssertTrue(app.staticTexts["Any notes?"].waitForExistence(timeout: 30), "pauses at the episode's end")
        let retry = app.buttons["Try again"]
        XCTAssertTrue(waitAllowingMicrophone(for: retry), "records by itself")
        retry.tap()
        let save = app.buttons["Save note"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), "records again")
        usleep(1_500_000)  // the new take starts 0.7 s after the tap; saved before 3 s of silence skip it
        save.tap()
        XCTAssertTrue(app.buttons["Send My Notes to AI"].waitForExistence(timeout: 15), "the second take is saved")
    }

    /// Lectern mode, last episode, nothing said: the end card, then Play plays (it used to play the
    /// last second and stop), and a chapter picked from the list leaves the card behind.
    func testPlayAndChaptersAfterTheEndOfThePlaylist() {
        openChapter("Review", lectern: true)
        app.buttons["Play"].tap()
        XCTAssertTrue(app.staticTexts["Any notes?"].waitForExistence(timeout: 30), "pauses at the episode's end")
        app.tapSkip()
        XCTAssertTrue(app.staticTexts["All done"].waitForExistence(timeout: 10), "the end card, nothing said")
        app.buttons["Play"].tap()
        sleep(3)
        XCTAssertTrue(app.buttons["Pause"].exists, "Play plays the last episode again")
        XCTAssertTrue(app.staticTexts["Part 1 · Episode 3 of 3"].exists)
        app.buttons["Pause"].tap()

        openChapter("Review", lectern: true, keepMode: true)
        app.buttons["Forward 10 seconds"].tap()
        app.buttons["Play"].tap()
        XCTAssertTrue(app.staticTexts["Any notes?"].waitForExistence(timeout: 15), "pauses at the end again")
        app.tapSkip()
        XCTAssertTrue(app.staticTexts["All done"].waitForExistence(timeout: 10), "the end card again")
        app.buttons["Episodes"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Welcome'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.staticTexts["Episode 1 of 3"].waitForExistence(timeout: 5), "the picked chapter plays")
        XCTAssertFalse(app.staticTexts["All done"].exists, "without the last playlist's end card")
    }

    /// Lectern mode (always hands-free) asks for the mic when it's picked. Denied, the pauses play on
    /// (they used to stop at every topic, phone in a pocket), and the alert offers Settings.
    func testHandsFreeWithoutTheMicPlaysOn() {
        app.terminate()
        app.resetAuthorizationStatus(for: .microphone)
        app.launch()
        let playlist = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'LecternSample'")).firstMatch
        XCTAssertTrue(playlist.waitForExistence(timeout: 10))
        playlist.tap()
        app.buttons["Pause after chapters"].tap()
        app.buttons["Lectern mode"].tap()
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 10), "asks for the mic when the mode is picked")
        // By name, and wait for the alert to go: on a slow simulator a tap by index can miss, and
        // Xcode's default interruption handler then taps "Allow".
        let dontAllow = alert.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Don'")).firstMatch
        XCTAssertTrue(dontAllow.waitForExistence(timeout: 5))
        dontAllow.tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 10), "the mic alert closes")
        app.buttons["Play"].tap()
        XCTAssertTrue(app.buttons["Open Settings"].waitForExistence(timeout: 15), "the alert offers Settings")
        XCTAssertTrue(app.buttons["Pause"].exists, "and playback goes on")
        app.buttons["OK"].tap()
        app.resetAuthorizationStatus(for: .microphone)  // the other tests record
    }

    private func openChapter(_ title: String, lectern: Bool, keepMode: Bool = false) {
        if !keepMode {
            let playlist = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'LecternSample'")).firstMatch
            XCTAssertTrue(playlist.waitForExistence(timeout: 10))
            playlist.tap()
            app.buttons["Pause after chapters"].tap()
            app.buttons[lectern ? "Lectern mode" : "Recall"].tap()
        }
        app.buttons["Episodes"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 5) || app.buttons["Play"].exists)
        if app.buttons["Pause"].exists { app.buttons["Pause"].tap() }
    }

    /// Waits for an element, allowing the microphone whenever the system asks. On a slow runner the
    /// permission alert can come several seconds after the tap, so it's checked until the element shows.
    private func waitAllowingMicrophone(for element: XCUIElement, timeout: TimeInterval = 20) -> Bool {
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        let deadline = Date.now.addingTimeInterval(timeout)
        while Date.now < deadline {
            if element.waitForExistence(timeout: 1) { return true }
            if alert.exists { alert.buttons.element(boundBy: 1).tap() }
        }
        return element.exists
    }
}

extension XCUIApplication {
    /// Taps Skip at a pause: the one on the recording sheet when hands-free has opened the mic, or the
    /// one on the pause card if it hasn't yet. Both play on without a note.
    func tapSkip(file: StaticString = #filePath, line: UInt = #line) {
        let skip = buttons.matching(identifier: "Skip")
        let deadline = Date.now.addingTimeInterval(5)
        while Date.now < deadline {
            if let button = skip.allElementsBoundByIndex.last(where: { $0.isHittable }) {
                button.tap()
                return
            }
            usleep(200_000)
        }
        XCTFail("No Skip button to tap", file: file, line: line)
    }
}
