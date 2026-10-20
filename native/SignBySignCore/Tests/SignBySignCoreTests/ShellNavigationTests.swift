import XCTest
@testable import SignBySignCore

final class ShellNavigationTests: XCTestCase {
    func testFiveTabsMapToTheirRootScreens() {
        XCTAssertEqual(MainTab.allCases.map(\.screen),
                       [.home, .capture, .mySigns, .review, .settings])
        var sut = ShellNavigation()
        for tab in MainTab.allCases {
            sut.select(tab)
            XCTAssertEqual(sut.currentScreen, tab.screen)
            XCTAssertTrue(sut.showsTabBar)
        }
    }

    func testImmersiveRoutesHideTabBarAndBackRestoresCaller() {
        var sut = ShellNavigation()
        sut.select(.review)
        sut.push(.countPicker)
        XCTAssertFalse(sut.showsTabBar)
        XCTAssertEqual(sut.currentScreen, .countPicker)
        sut.back()
        XCTAssertEqual(sut.currentScreen, .review)
        XCTAssertTrue(sut.showsTabBar)

        sut.select(.capture)
        sut.push(.analysis)
        sut.back()
        XCTAssertEqual(sut.currentScreen, .capture)
    }

    func testCardZoomBackAndCloseReturnToExpectedScreens() {
        var sut = ShellNavigation()
        sut.push(.card)
        sut.push(.zoom)
        XCTAssertEqual(sut.currentScreen, .zoom)
        sut.back()
        XCTAssertEqual(sut.currentScreen, .card)
        sut.push(.explanation)
        sut.closeToLearn()
        XCTAssertEqual(sut.currentScreen, .home)
        XCTAssertTrue(sut.showsTabBar)
    }

    func testSelectingTabClearsImmersiveStack() {
        var sut = ShellNavigation()
        sut.push(.card)
        sut.select(.settings)
        XCTAssertEqual(sut.currentScreen, .settings)
        XCTAssertTrue(sut.showsTabBar)
    }
}
