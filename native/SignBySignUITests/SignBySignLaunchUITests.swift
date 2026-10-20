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
}
