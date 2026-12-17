import XCTest

/// Share with AI opens from a playlist's menu and explains itself, without touching the network.
final class AIConnectorUITests: XCTestCase {
    func testShareWithAIOpensFromAPlaylistsMenu() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-sample"]
        app.launch()
        let playlist = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'LecternSample'")).firstMatch
        XCTAssertTrue(playlist.waitForExistence(timeout: 10))

        playlist.press(forDuration: 1)
        // Off: "Share with AI…". On (a simulator connected before): the toggle and "AI Connector…".
        let firstTime = app.buttons["Share with AI…"].firstMatch
        (firstTime.waitForExistence(timeout: 3) ? firstTime : app.buttons["AI Connector…"].firstMatch).tap()
        XCTAssertTrue(app.navigationBars["Share with AI"].waitForExistence(timeout: 5))
        // Off: share everything in one tap. On (a simulator that was connected before): the three steps.
        let shareAll = app.buttons["Share All Playlists"]
        let steps = app.staticTexts["Connect your AI"]
        XCTAssertTrue(shareAll.waitForExistence(timeout: 3) || steps.exists)
        app.buttons["Done"].tap()
    }
}
