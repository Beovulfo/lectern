import XCTest

/// Launches Lectern with a generated sample folder and drives the main listening flow.
final class PlaybackUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitest-sample", "-quizMode", "off"]
        app.launch()
    }

    private func openSamplePlaylist() {
        let playlist = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'LecternSample'")).firstMatch
        XCTAssertTrue(playlist.waitForExistence(timeout: 10), "Sample playlist should be listed")
        playlist.tap()
        XCTAssertTrue(app.staticTexts["Chapter 1 of 3"].waitForExistence(timeout: 10))
    }

    func testPlayAndPause() {
        openSamplePlaylist()
        app.buttons["Play"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 5), "Play should turn into Pause")
        app.buttons["Pause"].tap()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 5))
    }

    func testNextChapterMovesIntoSubfolderSection() {
        openSamplePlaylist()
        app.buttons["Next chapter"].tap()
        XCTAssertTrue(app.staticTexts["Part 1 · Chapter 2 of 3"].waitForExistence(timeout: 5))
        app.buttons["Previous chapter"].tap()
        XCTAssertTrue(app.staticTexts["Chapter 1 of 3"].waitForExistence(timeout: 5))
    }

    func testChapterStripTapJumps() {
        openSamplePlaylist()
        // Chapter 1 of the sample has topics, so the strip hides there; start from chapter 2.
        app.buttons["Next chapter"].tap()
        let strip = app.descendants(matching: .any)["chapterStrip"]
        XCTAssertTrue(strip.waitForExistence(timeout: 5))
        strip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["Part 1 · Chapter 2 of 3"].waitForExistence(timeout: 2),
                      "Tapping the current chapter changes nothing")
        strip.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["Part 1 · Chapter 3 of 3"].waitForExistence(timeout: 5),
                      "Tapping the last segment should play the last chapter")
        strip.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["Chapter 1 of 3"].waitForExistence(timeout: 5))
    }

    func testChapterListShowsSectionsAndJumps() {
        openSamplePlaylist()
        app.buttons["Chapters"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["Part 1"].waitForExistence(timeout: 5),
                      "Subfolder header should show")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Review'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Part 1 · Chapter 3 of 3"].waitForExistence(timeout: 5))
    }

    func testMarkListenedInPreviewShowsOnLibraryCard() {
        let playlist = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'LecternSample'")).firstMatch
        XCTAssertTrue(playlist.waitForExistence(timeout: 10))
        playlist.swipeRight()
        app.buttons["Preview"].tap()
        XCTAssertTrue(app.staticTexts["0 of 3 listened"].waitForExistence(timeout: 5))
        app.buttons["Mark Retrieval listened"].tap()
        XCTAssertTrue(app.staticTexts["1 of 3 listened"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Mark Retrieval unlistened"].exists, "the check should turn into an unmark")
        app.buttons["Flagged"].tap()
        XCTAssertTrue(app.staticTexts["Nothing flagged"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS '1 of 3 listened'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "the library card should count the listened chapter")
    }

    func testTopicsCanBeFlaggedInChapters() {
        openSamplePlaylist()
        app.buttons["Chapters"].tap()
        XCTAssertTrue(app.staticTexts["Topics in this episode"].waitForExistence(timeout: 5), "topics list on top")
        let topic = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Next steps'")).firstMatch
        XCTAssertTrue(topic.exists)
        topic.swipeLeft()
        app.buttons["Flag"].tap()
        let flagged = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Remove flag from Next steps'")).firstMatch
        XCTAssertTrue(flagged.waitForExistence(timeout: 5), "the topic shows its flag")
        flagged.tap()
        let unflagged = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Flag Next steps'")).firstMatch
        XCTAssertTrue(unflagged.waitForExistence(timeout: 5), "the visible flag unflags it again")
    }

    func testQuizMeStopsAfterATopicAndSkipPlaysOn() {
        openSamplePlaylist()
        app.buttons["Pause after topics"].tap()
        app.buttons["Recall"].tap()
        app.buttons["Play"].tap()
        // The sample's first topic ends at 7 s.
        XCTAssertTrue(app.staticTexts["Your turn"].waitForExistence(timeout: 15), "playback stops to ask")
        XCTAssertTrue(app.buttons["Play"].exists, "and is paused")
        app.buttons["Skip"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 5), "Skip plays on")
        XCTAssertFalse(app.staticTexts["Your turn"].exists)
    }

    func testNotesAfterEachTopicAsksForANote() {
        openSamplePlaylist()
        app.buttons["Pause after topics"].tap()
        app.buttons["Lectern mode"].tap()
        app.buttons["Play"].tap()
        XCTAssertTrue(app.staticTexts["Any notes?"].waitForExistence(timeout: 15), "playback stops for a note")
        app.buttons["Skip"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 5), "Skip plays on")
    }

    func testSkipButtonsExist() {
        openSamplePlaylist()
        for label in ["Back 30 seconds", "Back 15 seconds", "Forward 15 seconds", "Forward 30 seconds"] {
            XCTAssertTrue(app.buttons[label].exists, "\(label) button should exist")
        }
    }
}
