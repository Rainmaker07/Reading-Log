import XCTest

/// Walks through the app with sample data and keeps a picture of each screen.
@MainActor
final class ScreenTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    private func launch(_ companion: String = "cat", dark: Bool = false, audio: Bool = false, unlocked: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-companion", companion] + (dark ? ["-dark"] : []) + (audio ? ["-audio"] : []) + (unlocked ? ["-unlocked"] : [])
        app.launch()
        return app
    }

    private func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Average brightness of a strip of background halfway down the screen.
    private func brightnessAtLeftEdge() -> Double {
        guard let image = XCUIScreen.main.screenshot().image.cgImage,
              let strip = image.cropping(to: CGRect(x: 2, y: image.height / 2, width: 8, height: 8)) else { return 1 }
        var pixel = [UInt8](repeating: 0, count: 4)
        let drawn = pixel.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(strip, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        return drawn ? Double(Int(pixel[0]) + Int(pixel[1]) + Int(pixel[2])) / 765 : 1
    }

    private func total(_ app: XCUIApplication) -> String { app.staticTexts["total"].label }

    func testTourAndNews() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-tour"]
        app.launch()
        XCTAssertTrue(app.buttons["Get started"].waitForExistence(timeout: 20))
        snap("40-tour-1")
        app.buttons["Get started"].tap()
        for page in 2...6 {
            XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 5))
            sleep(1)
            snap("40-tour-\(page)")
            app.buttons["Next"].tap()
        }
        XCTAssertTrue(app.buttons["Start reading"].waitForExistence(timeout: 5))
        sleep(1)
        snap("40-tour-7")
        app.buttons["Start reading"].tap()
        XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 10))

        app.terminate()
        app.launchArguments = ["-demo", "-news"]
        app.launch()
        XCTAssertTrue(app.buttons["Got it"].waitForExistence(timeout: 20))
        snap("41-news")
        app.buttons["Got it"].tap()
        XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 10))
    }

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

        XCTAssertTrue(app.tabBars.buttons["Together"].exists, "Together is not in the tab bar")
        for (i, tab) in ["Goals", "Journey", "Library"].enumerated() {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(app.navigationBars[tab].waitForExistence(timeout: 5))
            snap("0\(i + 2)-\(tab.lowercased())")
        }
        app.swipeUp()
        snap("05-library-pictures")
    }

    func testSwitchingBooks() {
        let app = launch()
        XCTAssertTrue(app.buttons["Switch book"].waitForExistence(timeout: 20))
        app.buttons["Switch book"].tap()
        XCTAssertTrue(app.navigationBars["Reading now"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Add a book"].exists)
        sleep(1)
        snap("42-switch-book")

        // The other look, chosen as Settings would save it.
        app.terminate()
        app.launchArguments += ["-seeThroughBookSheet", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["Switch book"].waitForExistence(timeout: 20))
        app.buttons["Switch book"].tap()
        XCTAssertTrue(app.navigationBars["Reading now"].waitForExistence(timeout: 5))
        sleep(1)
        snap("43-switch-book-see-through")

        app.terminate()
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Library"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Library"].tap()
        app.buttons["More"].tap()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        snap("45-settings")
    }

    /// Pictures of what plays after a nudge and a cheer. It was reported as not showing, so this only records
    /// what happens and doesn't hold back a build.
    func testNudgeAndCheerPlay() {
        let app = launch()
        XCTAssertTrue(app.tabBars.buttons["Together"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Together"].tap()
        XCTAssertTrue(app.navigationBars["Together"].waitForExistence(timeout: 5))
        sleep(4)
        for (name, label) in [("nudge", "Nudge Alex"), ("cheer", "Cheer Alex")] {
            let button = app.buttons[label]
            guard button.waitForExistence(timeout: 5) else { snap("44-\(name)-no-button"); continue }
            button.tap()
            usleep(300_000)
            snap("44-\(name)-1")
            usleep(700_000)
            snap("44-\(name)-2")
            sleep(3)
        }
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

    /// The Lock Screen's Finish button has to work whatever is open in the app.
    func testFinishLinkClosesAnOpenSheet() {
        let app = launch()
        XCTAssertTrue(app.buttons["timer"].waitForExistence(timeout: 20))
        app.buttons["timer"].tap()
        XCTAssertTrue(app.buttons["Back to Today"].waitForExistence(timeout: 5))
        app.buttons["Back to Today"].tap()
        XCTAssertTrue(app.buttons["Choose a picture"].waitForExistence(timeout: 5))
        app.buttons["Choose a picture"].tap()
        XCTAssertTrue(app.buttons["companion-owl"].waitForExistence(timeout: 5))
        XCUIDevice.shared.system.open(URL(string: "readinglog://finish")!)
        let ask = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Open"]
        if ask.waitForExistence(timeout: 3) { ask.tap() }
        XCTAssertTrue(app.buttons["pageUp"].waitForExistence(timeout: 10))
        snap("15-finish-link")
    }

    func testListening() {
        let app = launch(audio: true)
        XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 20))
        snap("12-today-audiobook")
        app.buttons["add10"].tap()
        // Ten minutes of listening count as five pages.
        expectation(for: NSPredicate(format: "label == '37'"), evaluatedWith: app.staticTexts["total"])
        waitForExpectations(timeout: 5)
        app.buttons["currentBook"].tap()
        XCTAssertTrue(app.buttons["minuteUp"].waitForExistence(timeout: 5))
        app.buttons["minuteUp"].tap()
        snap("13-log-audiobook")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["Discard changes"].waitForExistence(timeout: 5))
        snap("16-discard")
        app.buttons["Discard changes"].tap()
        XCTAssertTrue(app.buttons["timer"].waitForExistence(timeout: 5))
        app.buttons["timer"].tap()
        XCTAssertTrue(app.buttons["finishSession"].waitForExistence(timeout: 5))
        sleep(2)
        snap("14-session-audiobook")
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

    func testTypingAPageAndReachingTheGoal() {
        let app = launch()
        XCTAssertTrue(app.buttons["currentBook"].waitForExistence(timeout: 20))
        app.buttons["currentBook"].tap()
        XCTAssertTrue(app.buttons["page"].waitForExistence(timeout: 5))
        app.buttons["page"].tap()
        let field = app.alerts.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("412")
        snap("17-type-page")
        app.alerts.buttons["Set"].tap()
        XCTAssertTrue(app.staticTexts["+20 pages"].waitForExistence(timeout: 5))
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 5))
        XCTAssertEqual(total(app), "52")
        usleep(900_000)
        snap("18-celebration")
    }

    func testBookPage() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Library"].tap()
        app.buttons["Emma, Jane Austen"].tap()
        XCTAssertTrue(app.navigationBars["Emma"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.descendants(matching: .any)["rating"].firstMatch.value as? String, "5 of 5 stars")
        snap("60-book-page")
        app.navigationBars["Emma"].buttons["Edit"].tap()
        XCTAssertTrue(app.navigationBars["Edit book"].waitForExistence(timeout: 5))
        app.swipeUp()
        snap("61-edit-finished")
        app.navigationBars["Edit book"].buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["Read again"].waitForExistence(timeout: 5))
        app.buttons["Read again"].tap()
        XCTAssertTrue(app.buttons["Log reading"].waitForExistence(timeout: 5))
        app.swipeUp()
        sleep(1)
        snap("62-reading-again")
    }

    func testDayAndEntries() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Journey"].tap()
        app.buttons["Week"].tap()
        let today = Date().formatted(.dateTime.day().month(.wide))
        let day = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", today + ",")).firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: 5))
        day.tap()
        XCTAssertTrue(app.buttons["Add reading"].waitForExistence(timeout: 5))
        snap("63-day")
        app.buttons["Add reading"].tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 5))
        let pages = app.textFields["Pages"]
        pages.tap()
        pages.typeText("9")
        snap("64-add-to-day")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Add reading"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["41 of 50 pages"].waitForExistence(timeout: 5))
        app.buttons.matching(NSPredicate(format: "label CONTAINS '9 pages'")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Edit entry"].waitForExistence(timeout: 5))
        snap("65-edit-entry")
    }

    func testWrapped() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Journey"].tap()
        app.buttons["Year"].tap()
        XCTAssertTrue(app.buttons["wrapped"].waitForExistence(timeout: 5))
        app.buttons["wrapped"].tap()
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 5))
        for card in 1...8 {
            sleep(1)
            snap("70-wrapped-\(card)")
            if app.buttons["Share"].isHittable { break }
            app.swipeLeft()
        }
        XCTAssertTrue(app.buttons["Share"].isHittable)
        app.buttons["Close"].tap()
        XCTAssertTrue(app.navigationBars["Journey"].waitForExistence(timeout: 5))
    }

    func testQuotesBackupAndGoalOptions() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Library"].tap()
        app.buttons["More"].tap()
        app.buttons["Quotes and notes"].tap()
        XCTAssertTrue(app.navigationBars["Quotes and notes"].waitForExistence(timeout: 5))
        snap("66-quotes")
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 5))
        sleep(1)
        app.buttons["More"].tap()
        app.buttons["Import and backup"].tap()
        XCTAssertTrue(app.buttons["Save a backup"].waitForExistence(timeout: 5))
        snap("67-import-backup")
        app.buttons["Close"].firstMatch.tap()
        app.tabBars.buttons["Goals"].tap()
        app.buttons["Edit goals"].tap()
        XCTAssertTrue(app.switches["Daily reminder"].waitForExistence(timeout: 5))
        app.buttons["Quick buttons"].tap()
        XCTAssertTrue(app.navigationBars["Quick buttons"].waitForExistence(timeout: 5))
        sleep(1)
        snap("68-quick-buttons")
    }

    func testChallengesStreakAndTogether() {
        let app = launch()
        XCTAssertTrue(app.buttons["streak"].waitForExistence(timeout: 20))
        app.buttons["streak"].tap()
        XCTAssertTrue(app.navigationBars["Your streak"].waitForExistence(timeout: 5))
        snap("80-streak")
        app.buttons["Close"].firstMatch.tap()
        app.tabBars.buttons["Goals"].tap()
        app.swipeUp()
        XCTAssertTrue(app.buttons["challenges"].waitForExistence(timeout: 5))
        snap("81-goals-challenges")
        app.buttons["challenges"].tap()
        XCTAssertTrue(app.navigationBars["Challenges"].waitForExistence(timeout: 5))
        sleep(1)
        snap("82-challenges")
        app.swipeUp()
        app.buttons["Badge shelf"].tap()
        XCTAssertTrue(app.navigationBars["Badges"].waitForExistence(timeout: 5))
        sleep(1)
        snap("83-badges")
        app.navigationBars["Badges"].buttons["Close"].tap()
        XCTAssertTrue(app.buttons["Make your own"].waitForExistence(timeout: 5))
        sleep(1)
        app.buttons["Make your own"].tap()
        XCTAssertTrue(app.navigationBars["New challenge"].waitForExistence(timeout: 5))
        app.buttons["Genre"].tap()
        snap("84-new-genre-challenge")
        app.buttons["Start challenge"].tap()
        XCTAssertTrue(app.navigationBars["Challenges"].waitForExistence(timeout: 5))
        app.navigationBars["Challenges"].buttons["Close"].tap()
        XCTAssertTrue(app.tabBars.buttons["Together"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Together"].tap()
        XCTAssertTrue(app.navigationBars["Together"].waitForExistence(timeout: 5))
        sleep(1)
        snap("85-together")
        app.buttons["Invite and privacy"].tap()
        XCTAssertTrue(app.navigationBars["Invite and privacy"].waitForExistence(timeout: 5))
        snap("86-invite")
    }

    func testDarkMode() {
        let app = launch(dark: true)
        XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 20))
        for tab in ["Goals", "Journey", "Library"] {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(app.navigationBars[tab].waitForExistence(timeout: 5))
            snap("30-dark-\(tab.lowercased())")
            XCTAssertLessThan(brightnessAtLeftEdge(), 0.3, "\(tab) is not dark")
        }
    }

    /// Adding a book keeps the Today screen's colours, whatever the phone's appearance.
    func testAddingABookMatchesToday() {
        for (name, isLight) in [("cat", true), ("reef", false)] {
            let app = launch(name, dark: isLight)
            XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 20))
            app.tabBars.buttons["Library"].tap()
            app.navigationBars["Library"].buttons["Add a book"].tap()
            XCTAssertTrue(app.buttons["Type it in"].waitForExistence(timeout: 5))
            sleep(1)
            snap("50-add-book-\(name)")
            if isLight {
                XCTAssertGreaterThan(brightnessAtLeftEdge(), 0.55)
            } else {
                XCTAssertLessThan(brightnessAtLeftEdge(), 0.45)
            }
            app.buttons["Type it in"].tap()
            XCTAssertTrue(app.navigationBars["New book"].waitForExistence(timeout: 5))
            sleep(1)
            snap("51-new-book-\(name)")
            app.navigationBars["New book"].buttons["Cancel"].tap()
            XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 5))
            app.buttons["Close"].tap()
            XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 5))
            sleep(1)
            // The sheet must not leave its colours behind.
            if isLight { XCTAssertLessThan(brightnessAtLeftEdge(), 0.3) } else { XCTAssertGreaterThan(brightnessAtLeftEdge(), 0.8) }
            app.terminate()
        }
    }

    func testNewPictures() {
        var app = launch(unlocked: true)
        XCTAssertTrue(app.buttons["Choose a picture"].waitForExistence(timeout: 20))
        app.buttons["Choose a picture"].tap()
        XCTAssertTrue(app.buttons["companion-owl"].waitForExistence(timeout: 5))
        for page in 1...4 {
            snap("40-gallery-\(page)")
            app.swipeUp()
            sleep(1)
        }
        app.terminate()
        for name in ["capybara", "hedgehog", "dragon", "bookshelf", "tea", "reef", "space"] {
            app = launch(name)
            XCTAssertTrue(app.staticTexts["total"].waitForExistence(timeout: 20))
            sleep(1)
            snap("41-today-\(name)")
            app.terminate()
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
