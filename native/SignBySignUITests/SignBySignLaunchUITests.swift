import XCTest

final class SignBySignLaunchUITests: XCTestCase {
    func testNativeAppOpens() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()

        XCTAssertTrue(app.staticTexts["onboarding.title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["onboarding.start"].exists)
        XCTAssertEqual(app.alerts.count, 0)
        attachScreenshot(of: app, named: "Onboarding")
    }

    func testJapaneseLaunchCopyIsBundled() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()

        let title = app.staticTexts["onboarding.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "街で見つけた韓国語を、読めるように。")
        app.buttons["onboarding.start"].tap()
        XCTAssertTrue(app.buttons["tab.learn"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["tab.learn"].label, "学ぶ")
        XCTAssertTrue(app.staticTexts["home.selectedCount"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "看板 8 枚")
    }

    func testOnboardingPersistsOnlyAfterStart() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.terminate()

        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        XCTAssertEqual(app.alerts.count, 0)
        attachScreenshot(of: app, named: "App shell")
        XCTAssertTrue(app.buttons["tab.learn"].waitForExistence(timeout: 5))
        app.terminate()

        app.launch()
        XCTAssertTrue(app.buttons["tab.learn"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["onboarding.start"].exists)
    }

    func testFiveTabsAndImmersiveClose() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()

        for tab in ["learn", "capture", "mySigns", "review", "settings"] {
            let button = app.buttons["tab.\(tab)"]
            XCTAssertTrue(button.exists)
            button.tap()
            XCTAssertTrue(button.isSelected)
        }
        app.terminate()

        app.launchArguments = ["-shell-route-preview-card"]
        app.launch()
        XCTAssertTrue(app.buttons["shell.dismiss"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["tab.learn"].exists)
        attachScreenshot(of: app, named: "Immersive shell")
        app.buttons["shell.dismiss"].tap()
        XCTAssertTrue(app.buttons["tab.learn"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["tab.learn"].isSelected)

        app.terminate()
        app.launchArguments = ["-shell-route-preview-explanation"]
        app.launch()
        let closeExplanation = app.buttons["shell.dismiss"]
        XCTAssertTrue(closeExplanation.waitForExistence(timeout: 5))
        XCTAssertEqual(closeExplanation.label, "Close")
        closeExplanation.tap()
        XCTAssertTrue(app.buttons["tab.learn"].waitForExistence(timeout: 5))
    }

    func testHomeCountsFiltersAndSavedScope() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()

        XCTAssertTrue(app.staticTexts["home.progressCount"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["home.progressCount"].label, "0/21")
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "8 signs")
        XCTAssertTrue(app.buttons["home.category.transport"].exists)

        app.buttons["home.category.transport"].tap()
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "3 signs")
        app.buttons["home.focus.explore_more"].tap()
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "13 signs")
        XCTAssertFalse(app.buttons["home.category.transport"].exists)

        app.buttons["home.focus.all"].tap()
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "21 signs")
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.staticTexts["home.selectedCount"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "21 signs")
        attachScreenshot(of: app, named: "Home · all signs")
    }

    func testDesignSystemWorksInBothThemes() {
        let app = XCUIApplication()
        app.launchArguments = ["-design-system-preview"]
        app.launch()

        XCTAssertTrue(app.staticTexts["design.title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["화장실  ·  Restrooms"].exists)
        XCTAssertTrue(app.buttons["design.primaryButton"].exists)
        attachScreenshot(of: app, named: "Peach theme")

        app.buttons["design.themeToggle"].tap()
        XCTAssertEqual(app.buttons["design.themeToggle"].label, "Day")
        XCTAssertTrue(app.buttons["Review"].exists)
        XCTAssertTrue(app.buttons["Listen"].exists)
        XCTAssertTrue(app.buttons["Zoom"].exists)
        XCTAssertTrue(app.buttons["I know"].exists)
        attachScreenshot(of: app, named: "Night theme")
    }

    func testDesignSystemAtAccessibilityTextSize() {
        let app = XCUIApplication()
        app.launchArguments = [
            "-design-system-preview",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ]
        app.launch()

        XCTAssertTrue(app.staticTexts["design.title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["design.themeToggle"].isHittable)
        XCTAssertTrue(app.staticTexts["Learn"].exists)
        attachScreenshot(of: app, named: "Large text")
    }

    private func attachScreenshot(of app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
