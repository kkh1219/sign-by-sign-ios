import XCTest
import SignBySignCore
@testable import SignBySignDesignSystem

final class SignThemeTests: XCTestCase {
    func testThemesHaveDistinctCompleteSurfaces() {
        let light = SignTheme(appearance: .light)
        let dark = SignTheme(appearance: .dark)
        XCTAssertEqual(light.background.hex, 0xFFF8F7)
        XCTAssertEqual(dark.background.hex, 0x100F16)
        XCTAssertNotEqual(light.surface, dark.surface)
        XCTAssertNotEqual(light.modal, dark.modal)
        XCTAssertNotEqual(light.overlay, dark.overlay)
        XCTAssertNotEqual(light.progressTrack, dark.progressTrack)
        XCTAssertNotEqual(light.progressStart, dark.progressStart)
        XCTAssertNotEqual(light.cardBorder, dark.cardBorder)
    }

    func testReadableTextContrastsOnItsSurfaces() {
        for appearance in [Appearance.light, .dark] {
            let theme = SignTheme(appearance: appearance)
            XCTAssertGreaterThanOrEqual(theme.ink.contrastRatio(against: theme.background), 4.5)
            XCTAssertGreaterThanOrEqual(theme.muted.contrastRatio(against: theme.background), 4.5)
            XCTAssertGreaterThanOrEqual(theme.ink.contrastRatio(against: theme.surface), 4.5)
            XCTAssertGreaterThanOrEqual(theme.secondaryText.contrastRatio(against: theme.secondaryFill), 4.5)
            XCTAssertGreaterThanOrEqual(theme.primaryText.contrastRatio(against: theme.primaryStart), 4.5)
            XCTAssertGreaterThanOrEqual(theme.primaryText.contrastRatio(against: theme.primaryEnd), 4.5)
        }
    }

    func testMinimumTapTargetAndCardGeometry() {
        XCTAssertGreaterThanOrEqual(SignMetrics.minimumTapTarget, 44)
        XCTAssertEqual(SignMetrics.primaryButtonHeight, 56)
        XCTAssertEqual(SignMetrics.cardCornerRadius, 28)
        XCTAssertEqual(SignMetrics.roundActionDiameter, 58)
    }
}
