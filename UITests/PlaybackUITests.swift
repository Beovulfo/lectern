import XCTest

/// Launches Lectern with a generated sample folder and drives the main listening flow.
final class PlaybackUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitest-sample"]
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
        app.buttons["Mark Recall listened"].tap()
        XCTAssertTrue(app.staticTexts["1 of 3 listened"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Mark Recall unlistened"].exists, "the check should turn into an unmark")
        app.buttons["Flagged"].tap()
        XCTAssertTrue(app.staticTexts["Nothing flagged"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS '1 of 3 listened'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "the library card should count the listened chapter")
    }

    func testTopicRowMovesBetweenTopics() {
        openSamplePlaylist()
        let firstTopic = app.buttons["Topic 1 of 3, Hello"]
        XCTAssertTrue(firstTopic.waitForExistence(timeout: 5), "the topic playing should show under the transcript")
        app.buttons["Next topic"].tap()
        XCTAssertTrue(app.buttons["Topic 2 of 3, How it works"].waitForExistence(timeout: 5))
        app.buttons["Replay topic"].tap()  // in its first seconds: back to the topic before
        XCTAssertTrue(firstTopic.waitForExistence(timeout: 5))
        firstTopic.tap()
        XCTAssertTrue(app.staticTexts["0 of 3 topics covered"].waitForExistence(timeout: 5), "tap opens the outline")
        app.buttons["Topic 3, Next steps"].swipeLeft()
        app.buttons["Flag"].tap()
        XCTAssertTrue(app.buttons["Replay flagged (1)"].waitForExistence(timeout: 5))
        app.buttons["Replay flagged (1)"].tap()
        XCTAssertTrue(app.staticTexts["Playing flagged topics"].waitForExistence(timeout: 5))
    }

    func testSkipButtonsExist() {
        openSamplePlaylist()
        for label in ["Back 30 seconds", "Back 15 seconds", "Forward 15 seconds", "Forward 30 seconds"] {
            XCTAssertTrue(app.buttons[label].exists, "\(label) button should exist")
        }
    }
}
