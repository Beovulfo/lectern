import XCTest

/// Every extra opens for everyone while nothing needs the unlock, and shows the unlock card
/// instead when it does (launched with `-uitest-lock-extras`, which locks them all).
final class ExtrasUITests: XCTestCase {
    private func launch(locked: Bool) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-sample"] + (locked ? ["-uitest-lock-extras"] : [])
        app.launch()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'LecternSample'"))
            .firstMatch.waitForExistence(timeout: 10))
        return app
    }

    private func open(_ button: String, in app: XCUIApplication) {
        app.buttons[button].firstMatch.tap()
    }

    func testStatsAndAppearanceAreOpenToEveryone() {
        let app = launch(locked: false)
        open("Listening stats", in: app)
        XCTAssertTrue(app.navigationBars["Stats"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Part of Lectern Extras"].exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()

        open("Appearance", in: app)
        XCTAssertTrue(app.navigationBars["Appearance"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Part of Lectern Extras"].exists)
    }

    func testLockedExtrasShowTheUnlockCard() {
        let app = launch(locked: true)
        open("Listening stats", in: app)
        XCTAssertTrue(app.staticTexts["Part of Lectern Extras"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        open("Appearance", in: app)
        XCTAssertTrue(app.staticTexts["Part of Lectern Extras"].waitForExistence(timeout: 5))
    }
}
