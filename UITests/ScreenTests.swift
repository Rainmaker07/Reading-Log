import XCTest

/// Walks through the app with sample data and keeps a picture of each screen.
@MainActor
final class ScreenTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    private func launch(_ companion: String = "cat") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-companion", companion]
        app.launch()
        return app
    }

    private func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func total(_ app: XCUIApplication) -> String { app.staticTexts["total"].label }

    func testLoggingAndTabs() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 20))
        XCTAssertEqual(total(app), "32")
        snap("01-today")
        app.buttons["add10"].tap()
        expectation(for: NSPredicate(format: "label == '42'"), evaluatedWith: app.staticTexts["total"])
        waitForExpectations(timeout: 5)
        app.buttons["Undo last entry"].tap()
        expectation(for: NSPredicate(format: "label == '32'"), evaluatedWith: app.staticTexts["total"])
        waitForExpectations(timeout: 5)

        for (i, tab) in ["Goals", "Journey", "Library"].enumerated() {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(app.navigationBars[tab].waitForExistence(timeout: 5))
            snap("0\(i + 2)-\(tab.lowercased())")
        }
        app.swipeUp()
        snap("05-library-pictures")
    }

    func testSessionToLog() {
        let app = launch()
        XCTAssertTrue(app.buttons["timer"].waitForExistence(timeout: 20))
        app.buttons["timer"].tap()
        XCTAssertTrue(app.buttons["finishSession"].waitForExistence(timeout: 5))
        sleep(2)
        snap("06-session")
        app.buttons["finishSession"].tap()
        XCTAssertTrue(app.buttons["pageUp"].waitForExistence(timeout: 5))
        app.buttons["pageUp"].tap()
        app.buttons["pageUp"].tap()
        XCTAssertTrue(app.staticTexts["+2 pages"].waitForExistence(timeout: 5))
        snap("07-log")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 5))
        XCTAssertEqual(total(app), "34")
    }

    func testPicturesAndGoals() {
        let app = launch()
        XCTAssertTrue(app.buttons["Choose a picture"].waitForExistence(timeout: 20))
        app.buttons["Choose a picture"].tap()
        XCTAssertTrue(app.buttons["companion-owl"].waitForExistence(timeout: 5))
        snap("08-pictures")
        app.buttons["companion-owl"].tap()
        XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 5))
        sleep(1)
        snap("09-today-owl")
        app.tabBars.buttons["Goals"].tap()
        app.buttons["Edit goals"].tap()
        app.buttons["Minutes"].tap()
        snap("10-edit-goals")
        app.buttons["Done"].tap()
        app.tabBars.buttons["Today"].tap()
        XCTAssertTrue(app.buttons["add15"].waitForExistence(timeout: 5))
        snap("11-today-minutes")
    }

    func testDarkMode() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        let app = launch()
        XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 20))
        for tab in ["Goals", "Journey", "Library"] {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(app.navigationBars[tab].waitForExistence(timeout: 5))
            snap("30-dark-\(tab.lowercased())")
        }
    }

    func testOtherPictures() {
        for name in ["stack", "hills", "sea", "city", "rabbit", "frog"] {
            let app = launch(name)
            XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 20))
            sleep(1)
            snap("20-today-\(name)")
            app.terminate()
        }
    }
}
