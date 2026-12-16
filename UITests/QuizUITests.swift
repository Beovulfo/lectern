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
        app.buttons["Pause after topics"].tap()
        app.buttons["Recall"].tap()
        app.buttons["Play"].tap()

        XCTAssertTrue(app.staticTexts["Your turn"].waitForExistence(timeout: 15), "stops after the first topic")
        app.buttons["Record a note"].tap()
        allowMicrophone()
        let save = app.buttons["Save answer"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), "records the answer")
        save.tap()

        XCTAssertTrue(app.staticTexts["How it works"].waitForExistence(timeout: 15), "asks after the second topic")
        app.buttons["Skip"].tap()
        XCTAssertTrue(app.staticTexts["Next steps"].waitForExistence(timeout: 15), "and after the last one")
        app.buttons["Skip"].tap()

        let check = app.buttons["Evaluate My Answers with AI"]
        XCTAssertTrue(check.waitForExistence(timeout: 10), "skipping the last topic still shows the results")
        XCTAssertTrue(app.buttons["Play"].exists, "and playback waits")
    }

    private func allowMicrophone() {
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        if alert.waitForExistence(timeout: 3) { alert.buttons.element(boundBy: 1).tap() }
    }
}
