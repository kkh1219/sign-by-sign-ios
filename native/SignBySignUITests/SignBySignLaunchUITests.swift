import XCTest

final class SignBySignLaunchUITests: XCTestCase {
    func testNativeAppOpens() {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.staticTexts["brand.title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["launch.destination"].waitForExistence(timeout: 5))
    }

    func testJapaneseLaunchCopyIsBundled() {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()

        let destination = app.staticTexts["launch.destination"]
        XCTAssertTrue(destination.waitForExistence(timeout: 5))
        XCTAssertEqual(destination.label, "街を歩きながら、看板から韓国語を覚えよう。")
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
