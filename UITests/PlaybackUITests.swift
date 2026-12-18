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
        XCTAssertTrue(app.staticTexts["Episode 1 of 3"].waitForExistence(timeout: 10))
    }

    /// Picks a chapter from the Chapters list (the player has no previous and next chapter buttons).
    private func pickChapter(_ title: String) {
        app.buttons["Episodes"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
    }

    func testPlayAndPause() {
        openSamplePlaylist()
        app.buttons["Play"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 5), "Play should turn into Pause")
        app.buttons["Pause"].tap()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 5))
    }

    func testPickingAChapterShowsItsSubfolderSection() {
        openSamplePlaylist()
        pickChapter("Retrieval")
        XCTAssertTrue(app.staticTexts["Part 1 · Episode 2 of 3"].waitForExistence(timeout: 5))
        pickChapter("Welcome")
        XCTAssertTrue(app.staticTexts["Episode 1 of 3"].waitForExistence(timeout: 5))
    }

    func testChapterStripTapJumps() {
        openSamplePlaylist()
        // Start from chapter 2, so taps on both sides of the current one can be checked.
        pickChapter("Retrieval")
        let strip = app.descendants(matching: .any)["chapterStrip"]
        XCTAssertTrue(strip.waitForExistence(timeout: 5))
        strip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["Part 1 · Episode 2 of 3"].waitForExistence(timeout: 2),
                      "Tapping the current chapter changes nothing")
        strip.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["Part 1 · Episode 3 of 3"].waitForExistence(timeout: 5),
                      "Tapping the last segment should play the last chapter")
        strip.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["Episode 1 of 3"].waitForExistence(timeout: 5))
    }

    /// With chapters the bar is drawn piece by piece; its touch area must still span the whole bar,
    /// or a drag on its right part goes to the screen behind (swipe back) instead of scrubbing.
    func testScrubBarSpansTheWidth() {
        openSamplePlaylist()
        let bar = app.sliders["Position"]
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(bar.frame.width, app.frame.width * 0.8)
    }

    func testChapterListShowsSectionsAndJumps() {
        openSamplePlaylist()
        app.buttons["Episodes"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["Part 1"].waitForExistence(timeout: 5),
                      "Subfolder header should show")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Review'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Part 1 · Episode 3 of 3"].waitForExistence(timeout: 5))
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
        app.buttons["Episodes"].tap()
        XCTAssertTrue(app.staticTexts["Chapters in this episode"].waitForExistence(timeout: 5), "topics list on top")
        let topic = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Next steps'")).firstMatch
        XCTAssertTrue(topic.exists)
        topic.swipeLeft()
        app.buttons["Flag"].tap()
        XCTAssertTrue(app.images["Flagged"].waitForExistence(timeout: 5), "the topic shows its flag")
    }

    func testQuizMeStopsAfterATopicAndSkipPlaysOn() {
        openSamplePlaylist()
        app.buttons["Pause after chapters"].tap()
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
        app.buttons["Pause after chapters"].tap()
        app.buttons["Lectern mode"].tap()
        app.buttons["Play"].tap()
        XCTAssertTrue(app.staticTexts["Any notes?"].waitForExistence(timeout: 15), "playback stops for a note")
        app.buttons["Skip"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 5), "Skip plays on")
    }

    func testSkipButtonsExist() {
        openSamplePlaylist()
        for label in ["Back 10 seconds", "Forward 10 seconds"] {
            XCTAssertTrue(app.buttons[label].exists, "\(label) button should exist")
        }
    }
}
