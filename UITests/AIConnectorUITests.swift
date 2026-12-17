import XCTest

/// The AI connector screen opens from the library and explains itself, without touching the network.
final class AIConnectorUITests: XCTestCase {
    func testTheConnectorScreenOpensFromTheLibrary() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-sample"]
        app.launch()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'LecternSample'"))
            .firstMatch.waitForExistence(timeout: 10))

        app.buttons["AI connector"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["AI Connector"].waitForExistence(timeout: 5))
        // Off: one button to turn it on. On (a simulator that was connected before): the three steps.
        let turnOn = app.buttons["Turn On"]
        let steps = app.staticTexts["Connect your AI"]
        XCTAssertTrue(turnOn.waitForExistence(timeout: 3) || steps.exists)
    }
}
