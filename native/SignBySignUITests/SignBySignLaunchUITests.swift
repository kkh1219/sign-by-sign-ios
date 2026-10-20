import XCTest

final class SignBySignLaunchUITests: XCTestCase {
    func testNativeAppOpens() {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.staticTexts["brand.title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["launch.destination"].waitForExistence(timeout: 5))
    }
}
