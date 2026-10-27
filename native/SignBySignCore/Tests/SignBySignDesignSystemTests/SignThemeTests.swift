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
        for palette in ThemePalette.allCases {
          for appearance in [Appearance.light, .dark] {
            let theme = SignTheme(appearance: appearance, palette: palette)
            XCTAssertGreaterThanOrEqual(theme.ink.contrastRatio(against: theme.background), 4.5)
            XCTAssertGreaterThanOrEqual(theme.muted.contrastRatio(against: theme.background), 4.5)
            XCTAssertGreaterThanOrEqual(theme.ink.contrastRatio(against: theme.surface), 4.5)
            XCTAssertGreaterThanOrEqual(theme.secondaryText.contrastRatio(against: theme.secondaryFill), 4.5)
            XCTAssertGreaterThanOrEqual(theme.primaryText.contrastRatio(against: theme.primaryStart), 4.5)
            XCTAssertGreaterThanOrEqual(theme.primaryText.contrastRatio(against: theme.primaryEnd), 4.5)
            if palette != .pink {
                XCTAssertGreaterThanOrEqual(SignColor(0xFFFFFF).contrastRatio(against: theme.knownFill), 4.5)
            }
            XCTAssertGreaterThanOrEqual(theme.reviewIcon.contrastRatio(against: theme.reviewFill), 3)
            XCTAssertGreaterThanOrEqual(theme.audioIcon.contrastRatio(against: theme.audioFill), 3)
          }
        }
    }

    func testEachPaletteHasDistinctLightAndDarkSurfacesAndAccents() {
        for palette in ThemePalette.allCases {
            let light = SignTheme(appearance: .light, palette: palette)
            let dark = SignTheme(appearance: .dark, palette: palette)
            XCTAssertNotEqual(light.background, dark.background)
            XCTAssertNotEqual(light.surface, dark.surface)
            XCTAssertNotEqual(light.primaryStart, dark.primaryStart)
            XCTAssertNotEqual(light.selectedFill, dark.selectedFill)
            XCTAssertNotEqual(light.tabSurface, dark.tabSurface)
        }
        let lightBackgrounds = Set(ThemePalette.allCases.map { SignTheme(appearance: .light, palette: $0).background.hex })
        let darkBackgrounds = Set(ThemePalette.allCases.map { SignTheme(appearance: .dark, palette: $0).background.hex })
        XCTAssertEqual(lightBackgrounds.count, ThemePalette.allCases.count)
        XCTAssertEqual(darkBackgrounds.count, ThemePalette.allCases.count)
    }

    func testMinimumTapTargetAndCardGeometry() {
        XCTAssertGreaterThanOrEqual(SignMetrics.minimumTapTarget, 44)
        XCTAssertEqual(SignMetrics.primaryButtonHeight, 56)
        XCTAssertEqual(SignMetrics.cardCornerRadius, 28)
        XCTAssertEqual(SignMetrics.roundActionDiameter, 58)
    }

    func testReducedMotionRemovesPressAndCardTransitionEffects() {
        let regular = SignMotionPolicy(reduceMotion: false)
        XCTAssertEqual(regular.pressedScale, 0.96)
        XCTAssertEqual(regular.cardExitDuration, 0.22)
        XCTAssertEqual(regular.cardExitDelay, 0.23)
        XCTAssertEqual(regular.cardRotationDegrees(horizontal: 50), 2)

        let reduced = SignMotionPolicy(reduceMotion: true)
        XCTAssertEqual(reduced.pressedScale, 1)
        XCTAssertEqual(reduced.cardExitDuration, 0)
        XCTAssertEqual(reduced.cardExitDelay, 0)
        XCTAssertEqual(reduced.cardRotationDegrees(horizontal: 50), 0)
    }
}
