import XCTest

/// "Add Folders": several folders picked at once become one playlist each, or one merged playlist.
/// The Files picker can't be driven in a test, so a launch argument opens the sheet on sample folders:
/// Biology, Physics and a second LecternSample are new, Notes has no audio, and LecternSample is added.
final class AddFoldersUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitest-sample", "-uitest-add-folders"]
        app.launch()
    }

    func testAddsOnePlaylistPerFolder() {
        XCTAssertTrue(app.staticTexts["3 playlists will be created"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Already in your library"].exists)
        XCTAssertTrue(app.staticTexts["No audio files, skipped"].exists)
        XCTAssertTrue(app.staticTexts["LecternSample 2"].exists, "a name in the library gets a number")
        app.navigationBars["Add Folders"].buttons["Add"].tap()  // the library's + is also "Add"
        for name in ["Biology", "Physics", "LecternSample 2"] {
            let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 5), "\(name) should be in the library")
        }
    }

    func testLeavingOneOutAndMerging() {
        XCTAssertTrue(app.staticTexts["3 playlists will be created"].waitForExistence(timeout: 10))
        app.staticTexts["Physics"].tap()
        XCTAssertTrue(app.staticTexts["2 playlists will be created"].waitForExistence(timeout: 5))
        // iOS 26: a tap at the row's centre lands on the label, which doesn't flip the switch.
        app.switches.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["1 playlist with 2 sections will be created"].waitForExistence(timeout: 5))
        app.navigationBars["Add Folders"].buttons["Add"].tap()  // the library's + is also "Add"
        let chapter = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Chapter 1 of 5'")).firstMatch
        XCTAssertTrue(chapter.waitForExistence(timeout: 10),
                      "the merged playlist opens with both folders' episodes")
    }

    /// Picking one parent folder ("Courses") whose audio is all in subfolders lists those subfolders.
    func testParentFolderOffersAPlaylistPerSubfolder() {
        app.terminate()
        app.launchArguments = ["-uitest-sample", "-uitest-add-parent"]
        app.launch()
        XCTAssertTrue(app.staticTexts["3 playlists will be created"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'From Courses'")).firstMatch.exists)
        app.switches.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["1 playlist with 3 sections will be created"].waitForExistence(timeout: 5))
        app.navigationBars["Add Folders"].buttons["Add"].tap()  // the library's + is also "Add"
        let chapter = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Chapter 1 of 7'")).firstMatch
        XCTAssertTrue(chapter.waitForExistence(timeout: 10), "merging every subfolder adds the parent as one playlist")
    }
}
