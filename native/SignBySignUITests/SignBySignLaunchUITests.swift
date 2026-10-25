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
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "看板 51 枚")
        app.buttons["home.practice"].tap()
        app.buttons["sessionSetup.start"].tap()
        let progress = app.descendants(matching: .any)["study.progressBar"]
        XCTAssertTrue(progress.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.label, "学習の進み具合")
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
        XCTAssertEqual(app.staticTexts["home.progressCount"].label, "0/145")
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "51 signs")
        XCTAssertTrue(app.buttons["home.category.transport"].exists)

        let transport = app.buttons["home.category.transport"]
        scrollHomeTo(transport, in: app)
        transport.tap()
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "23 signs")
        scrollHomeTo(app.buttons["home.focus.explore_more"], in: app)
        app.buttons["home.focus.explore_more"].tap()
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "94 signs")
        XCTAssertFalse(app.buttons["home.category.transport"].exists)

        app.buttons["home.focus.all"].tap()
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "145 signs")
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.staticTexts["home.selectedCount"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "145 signs")
        attachScreenshot(of: app, named: "Home · all signs")
    }

    func testHomeBrandRemainsVisibleBelowStatusBarAfterScrolling() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        let brand = app.staticTexts["brand.title"]
        XCTAssertTrue(brand.waitForExistence(timeout: 5))
        app.scrollViews.firstMatch.swipeUp()
        XCTAssertTrue(brand.isHittable, app.debugDescription)
        let statusBar = app.statusBars.firstMatch
        if statusBar.exists { XCTAssertGreaterThanOrEqual(brand.frame.minY, statusBar.frame.maxY) }
    }

    func testHomeScopeCategoriesAndPracticeAreVisibleWithoutScrolling() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()

        XCTAssertTrue(app.buttons["home.focus.must_know"].waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "Home · scope and category visibility")
        XCTAssertTrue(app.buttons["home.focus.must_know"].isHittable)
        XCTAssertTrue(app.buttons["home.category.transport"].isHittable)
        XCTAssertTrue(app.buttons["home.category.safety"].isHittable)
        XCTAssertTrue(app.buttons["home.practice"].isHittable)
    }

    func testCheckinStudyCardKeepsReadableFocusAndOriginalZoom() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["home.focus.explore_more"].tap()
        let stay = app.buttons["home.category.stay"]
        XCTAssertTrue(stay.waitForExistence(timeout: 5))
        scrollHomeTo(stay, in: app)
        stay.tap()
        app.buttons["home.practice"].tap()
        app.buttons["sessionSetup.start"].tap()
        XCTAssertTrue(app.images["study.photo.current"].waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "Check-in focused study card")
        XCTAssertFalse(app.buttons["study.action.zoom"].exists)
        app.images["study.photo.current"].tap()
        XCTAssertTrue(app.images["zoom.photo"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["체크인"].exists)
        attachScreenshot(of: app, named: "Check-in original zoom")
    }

    func testCountPickerAndReplacementCancellation() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["home.focus.all"].tap()
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "145 signs")
        app.buttons["home.practice"].tap()
        XCTAssertTrue(app.staticTexts["sessionSetup.title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["sessionSetup.choice.10"].exists)
        XCTAssertTrue(app.buttons["sessionSetup.choice.20"].exists)
        XCTAssertTrue(app.buttons["sessionSetup.choice.145"].exists)
        XCTAssertTrue(app.buttons["sessionSetup.choice.10"].isSelected)
        app.buttons["sessionSetup.choice.20"].tap()
        app.buttons["shell.dismiss"].tap()
        XCTAssertTrue(app.buttons["home.practice"].waitForExistence(timeout: 5))

        app.buttons["home.practice"].tap()
        XCTAssertTrue(app.buttons["sessionSetup.choice.10"].waitForExistence(timeout: 5))
        app.buttons["sessionSetup.start"].tap()
        XCTAssertTrue(app.staticTexts["session.currentProgress"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["session.currentProgress"].label, "Sign 1 of 10")
        XCTAssertTrue(app.images["study.photo.current"].exists)
        XCTAssertTrue(app.buttons["study.action.review"].exists)
        XCTAssertTrue(app.buttons["study.action.listen"].exists)
        XCTAssertFalse(app.buttons["study.action.zoom"].exists)
        XCTAssertTrue(app.buttons["study.action.known"].exists)
        app.buttons["shell.dismiss"].tap()
        XCTAssertTrue(app.buttons["home.chooseNewPractice"].waitForExistence(timeout: 5))
        app.buttons["home.chooseNewPractice"].tap()
        XCTAssertTrue(app.buttons["sessionSetup.choice.20"].waitForExistence(timeout: 5))
        app.buttons["sessionSetup.choice.20"].tap()
        app.buttons["sessionSetup.start"].tap()
        XCTAssertTrue(app.alerts["Start a new session?"].waitForExistence(timeout: 5))
        app.alerts.buttons["Keep current session"].tap()
        XCTAssertTrue(app.buttons["sessionSetup.choice.20"].isSelected)
        app.buttons["shell.dismiss"].tap()
        XCTAssertTrue(app.buttons["home.resume"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["home.resume"].label.contains("Sign 1 of 10"),
                      app.buttons["home.resume"].label)
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["home.resume"].waitForExistence(timeout: 5))
        scrollHomeTo(app.buttons["home.resume"], in: app)
        app.buttons["home.resume"].tap()
        XCTAssertTrue(app.staticTexts["session.currentProgress"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["session.currentProgress"].label, "Sign 1 of 10")
    }

    func testKnownSkipsExplanationAndReviewResumesSameExplanation() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["home.practice"].tap()
        XCTAssertTrue(app.buttons["sessionSetup.start"].waitForExistence(timeout: 5))
        app.buttons["sessionSetup.start"].tap()
        XCTAssertTrue(app.buttons["study.action.known"].waitForExistence(timeout: 5))
        app.buttons["study.action.known"].tap()
        let position = app.staticTexts["session.currentProgress"]
        let secondCard = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@", "Sign 2 of 10"), object: position
        )
        XCTAssertEqual(XCTWaiter.wait(for: [secondCard], timeout: 5), .completed)
        XCTAssertFalse(app.staticTexts["shell.screenTitle"].exists)

        app.buttons["study.action.review"].tap()
        XCTAssertTrue(app.staticTexts["Look & learn"].waitForExistence(timeout: 5))
        app.buttons["shell.dismiss"].tap()
        XCTAssertTrue(app.buttons["home.resume"].waitForExistence(timeout: 5))
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["home.resume"].waitForExistence(timeout: 5))
        scrollHomeTo(app.buttons["home.resume"], in: app)
        app.buttons["home.resume"].tap()
        XCTAssertTrue(app.staticTexts["Look & learn"].waitForExistence(timeout: 5))
        app.buttons["explanation.advance"].tap()
        XCTAssertTrue(app.staticTexts["session.currentProgress"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["session.currentProgress"].label, "Sign 3 of 10")
    }

    func testExplanationChoiceChangeAndNextCard() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["home.practice"].tap()
        app.buttons["sessionSetup.start"].tap()
        XCTAssertTrue(app.buttons["study.action.review"].waitForExistence(timeout: 5))
        app.buttons["study.action.review"].tap()

        XCTAssertTrue(app.staticTexts["explanation.korean"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["explanation.meaning"].exists)
        XCTAssertTrue(app.buttons["explanation.photo"].exists)
        XCTAssertTrue(app.buttons["explanation.listen"].exists)
        app.buttons["explanation.changeChoice"].tap()
        XCTAssertTrue(app.buttons["I know"].waitForExistence(timeout: 5))
        app.buttons["I know"].tap()
        XCTAssertTrue(app.staticTexts["I know"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["explanation.advance"].exists)
        app.buttons["explanation.advance"].tap()
        let position = app.staticTexts["session.currentProgress"]
        let second = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@", "Sign 2 of 10"), object: position
        )
        XCTAssertEqual(XCTWaiter.wait(for: [second], timeout: 5), .completed)
        app.buttons["study.action.review"].tap()
        let meaning = app.staticTexts["explanation.meaning"]
        XCTAssertTrue(meaning.waitForExistence(timeout: 5))
        app.scrollViews.firstMatch.swipeUp()
        let start = meaning.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -180)))
        let third = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@", "Sign 3 of 10"), object: position
        )
        XCTAssertEqual(XCTWaiter.wait(for: [third], timeout: 5), .completed)
    }

    func testReviewEmptyListDetailAndOneCardCompletion() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["tab.review"].tap()
        XCTAssertTrue(app.staticTexts["Nothing to review yet"].waitForExistence(timeout: 5))
        app.buttons["review.learn"].tap()
        app.buttons["home.practice"].tap()
        app.buttons["sessionSetup.start"].tap()
        app.buttons["study.action.review"].tap()
        XCTAssertTrue(app.buttons["explanation.advance"].waitForExistence(timeout: 5))
        app.buttons["shell.dismiss"].tap()
        app.buttons["tab.review"].tap()
        XCTAssertTrue(app.buttons["review.practice"].waitForExistence(timeout: 5))
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "review.card.")).firstMatch
        XCTAssertTrue(row.exists)
        let korean = row.staticTexts.firstMatch.label
        row.tap()
        XCTAssertTrue(app.staticTexts["explanation.meaning"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["explanation.changeChoice"].exists)
        XCTAssertFalse(app.buttons["explanation.advance"].exists)
        app.buttons["explanation.back"].tap()
        app.buttons["review.practice"].tap()
        XCTAssertTrue(app.staticTexts["sessionSetup.title"].waitForExistence(timeout: 5))
        app.buttons["sessionSetup.start"].tap()
        XCTAssertTrue(app.alerts["Start a new session?"].waitForExistence(timeout: 5))
        app.alerts.buttons["Start new session"].tap()
        XCTAssertTrue(app.staticTexts["session.currentProgress"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["session.currentProgress"].label, "Sign 1 of 1")
        app.buttons["study.action.review"].tap()
        XCTAssertTrue(app.buttons["explanation.advance"].waitForExistence(timeout: 5))
        app.buttons["explanation.advance"].tap()
        XCTAssertTrue(app.staticTexts["summary.title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[korean].exists)
        app.buttons["summary.primary"].tap()
        XCTAssertTrue(app.buttons["review.practice"].waitForExistence(timeout: 5))
    }

    func testListeningAndZoomingDoNotChangeStudyResponseOrPosition() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["home.practice"].tap()
        app.buttons["sessionSetup.start"].tap()
        XCTAssertTrue(app.staticTexts["session.currentProgress"].waitForExistence(timeout: 5))
        let listen = app.buttons["study.action.listen"]
        XCTAssertTrue(listen.isHittable)
        XCTAssertGreaterThan(listen.frame.width, app.buttons["study.action.review"].frame.width)
        XCTAssertFalse(app.buttons["study.action.zoom"].exists)
        listen.tap()
        XCTAssertEqual(app.staticTexts["session.currentProgress"].label, "Sign 1 of 10")
        app.images["study.photo.current"].tap()
        XCTAssertTrue(app.images["zoom.photo"].waitForExistence(timeout: 5))
        app.buttons["zoom.in"].tap()
        XCTAssertEqual(app.staticTexts["zoom.scale"].label, "150%")
        let zoomedPhoto = app.images["zoom.photo"]
        zoomedPhoto.pinch(withScale: 1.5, velocity: 1)
        XCTAssertNotEqual(app.staticTexts["zoom.scale"].label, "100%")
        let center = zoomedPhoto.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        center.press(forDuration: 0.05, thenDragTo: center.withOffset(CGVector(dx: 50, dy: 0)))
        app.buttons["zoom.reset"].tap()
        XCTAssertEqual(app.staticTexts["zoom.scale"].label, "100%")
        app.buttons["zoom.close"].tap()
        XCTAssertEqual(app.staticTexts["session.currentProgress"].label, "Sign 1 of 10")
        app.buttons["study.action.review"].tap()
        XCTAssertTrue(app.buttons["explanation.listen"].waitForExistence(timeout: 5))
        app.buttons["explanation.listen"].tap()
        app.buttons["explanation.photo"].tap()
        XCTAssertTrue(app.images["zoom.photo"].waitForExistence(timeout: 5))
        app.buttons["zoom.close"].tap()
        XCTAssertTrue(app.buttons["explanation.advance"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["study.action.known"].exists)
    }

    func testNoSmokingUsesKoreanDeviceSpeechWithoutChangingCard() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["home.practice"].tap()
        app.buttons["sessionSetup.start"].tap()
        let position = app.staticTexts["session.currentProgress"]
        for number in 2...6 {
            app.buttons["study.action.known"].tap()
            let next = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "label == %@", "Sign \(number) of 10"), object: position
            )
            XCTAssertEqual(XCTWaiter.wait(for: [next], timeout: 5), .completed)
        }
        app.buttons["study.action.listen"].tap()
        XCTAssertEqual(position.label, "Sign 6 of 10")
        XCTAssertTrue(app.buttons["study.action.review"].exists)
    }

    func testAudioFailureLeavesCardAndExplanationStateIntact() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-ui-testing-audio-fail"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["home.practice"].tap()
        app.buttons["sessionSetup.start"].tap()
        app.buttons["study.action.listen"].tap()
        XCTAssertTrue(app.staticTexts["study.audioError"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["session.currentProgress"].label, "Sign 1 of 10")
        app.buttons["study.action.review"].tap()
        XCTAssertTrue(app.buttons["explanation.listen"].waitForExistence(timeout: 5))
        app.buttons["explanation.listen"].tap()
        XCTAssertTrue(app.staticTexts["Audio isn't available. You can still study the sign."].exists)
        XCTAssertTrue(app.buttons["explanation.advance"].exists)
        XCTAssertTrue(app.staticTexts["I don't know"].exists)
    }

    func testThemeAndLanguageChangeKeepActiveSession() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        XCTAssertTrue(app.buttons["home.themeToggle"].waitForExistence(timeout: 5))
        app.buttons["home.themeToggle"].tap()
        XCTAssertEqual(app.buttons["home.themeToggle"].label, "Day")
        app.buttons["home.practice"].tap()
        app.buttons["sessionSetup.start"].tap()
        XCTAssertEqual(app.staticTexts["session.currentProgress"].label, "Sign 1 of 10")
        XCTAssertEqual(app.staticTexts["study.progressCompact"].label, "Sign 1 of 10")
        app.buttons["shell.dismiss"].tap()
        app.buttons["tab.settings"].tap()
        XCTAssertTrue(app.buttons["settings.theme.night"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["settings.theme.night"].isSelected)
        app.buttons["settings.language.ja"].tap()
        XCTAssertTrue(app.staticTexts["設定"].waitForExistence(timeout: 5))
        app.buttons["tab.learn"].tap()
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "看板 51 枚")
        scrollHomeTo(app.buttons["home.resume"], in: app)
        app.buttons["home.resume"].tap()
        XCTAssertEqual(app.staticTexts["session.currentProgress"].label, "10枚中1枚目")
        XCTAssertEqual(app.staticTexts["study.progressCompact"].label, "10枚中1枚目")
        app.buttons["shell.dismiss"].tap()
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["home.themeToggle"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["home.themeToggle"].label, "昼モード")
        XCTAssertTrue(app.buttons["home.resume"].exists)
    }

    func testResetConfirmationKeepsSettingsAndPrivacyHasClose() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["home.practice"].tap()
        app.buttons["sessionSetup.start"].tap()
        app.buttons["study.action.review"].tap()
        XCTAssertTrue(app.buttons["explanation.advance"].waitForExistence(timeout: 5))
        app.buttons["shell.dismiss"].tap()
        app.buttons["tab.settings"].tap()
        XCTAssertTrue(app.buttons["settings.reset"].waitForExistence(timeout: 5))
        app.switches["settings.autoPlay"].tap()
        app.buttons["settings.reset"].tap()
        XCTAssertTrue(app.alerts["Erase learning history?"].waitForExistence(timeout: 5))
        app.alerts.buttons["Cancel"].tap()
        app.buttons["tab.review"].tap()
        XCTAssertTrue(app.buttons["review.practice"].waitForExistence(timeout: 5))
        app.buttons["tab.settings"].tap()
        app.buttons["settings.privacy"].tap()
        XCTAssertTrue(app.staticTexts["If you agree to AI analysis, your sign photo is sent to the configured AI analysis service. It is not stored on our server."].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()
        app.buttons["settings.reset"].tap()
        app.alerts.buttons["Erase history"].tap()
        XCTAssertTrue(app.staticTexts["settings.resetDone"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.switches["settings.autoPlay"].value as? String, "1")
        app.buttons["tab.review"].tap()
        XCTAssertTrue(app.staticTexts["Nothing to review yet"].waitForExistence(timeout: 5))
        app.buttons["tab.learn"].tap()
        XCTAssertEqual(app.staticTexts["home.progressCount"].label, "0/145")
        XCTAssertFalse(app.buttons["home.resume"].exists)
    }

    func testCaptureExplainsStepsAndUnavailableCameraReturnsToPhotoChoice() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["tab.capture"].tap()
        XCTAssertTrue(app.staticTexts["capture.title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Take or choose a photo"].exists)
        XCTAssertTrue(app.staticTexts["Check the suggested meaning"].exists)
        XCTAssertTrue(app.staticTexts["Save and practice"].exists)
        app.buttons["capture.takePhoto"].tap()
        let cameraError = app.staticTexts["capture.error"]
        XCTAssertTrue(cameraError.waitForExistence(timeout: 5))
        let photoChoice = app.buttons["capture.choosePhoto"]
        XCTAssertTrue(photoChoice.isHittable,
                      "The suggested photo-library action should be visible with the error")
        XCTAssertLessThanOrEqual(photoChoice.frame.minY - cameraError.frame.maxY, 30,
                                 "The photo-library action should sit immediately below the error")
        app.terminate()
        app.launchArguments = []
        app.launch()
        app.buttons["tab.capture"].tap()
        XCTAssertTrue(app.staticTexts["capture.title"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["capture.error"].exists)
    }

    func testCapturePhotoPickerPreviewCanBeDiscarded() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["tab.capture"].tap()
        app.buttons["capture.choosePhoto"].tap()
        let firstPhoto = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
        XCTAssertTrue(firstPhoto.waitForExistence(timeout: 10), app.debugDescription)
        firstPhoto.tap()
        let add = app.buttons["Add"]
        if add.exists { add.tap() }
        XCTAssertTrue(app.staticTexts["capture.previewTitle"].waitForExistence(timeout: 10),
                      app.debugDescription)
        XCTAssertTrue(app.images["capture.previewPhoto"].exists)
        app.buttons["capture.discard"].tap()
        XCTAssertTrue(app.staticTexts["capture.title"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["capture.previewTitle"].exists)
    }

    func testAnalysisFailureOffersOnDeviceReadingDirectEntryAndNewPhoto() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["tab.capture"].tap()
        app.buttons["capture.choosePhoto"].tap()
        let firstPhoto = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
        XCTAssertTrue(firstPhoto.waitForExistence(timeout: 10))
        firstPhoto.tap()
        let add = app.buttons["Add"]
        if add.exists { add.tap() }
        XCTAssertTrue(app.staticTexts["capture.previewTitle"].waitForExistence(timeout: 10))

        app.scrollViews.firstMatch.swipeUp()
        let consent = app.switches["capture.analysisConsent"]
        XCTAssertTrue(consent.exists)
        consent.tap()
        XCTAssertEqual(consent.value as? String, "1", app.debugDescription)
        XCTAssertTrue(app.buttons["capture.analyze"].waitForExistence(timeout: 5), app.debugDescription)
        app.buttons["capture.analyze"].tap()
        XCTAssertTrue(app.staticTexts["capture.analysisError"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["capture.discard"].label.contains("Try a new photo"))
        app.scrollViews.firstMatch.swipeUp()
        let ocrFinished = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            app.buttons.matching(identifier: "capture.ocrCandidate").count > 0
                || app.staticTexts["capture.ocrNoText"].exists
                || app.staticTexts["capture.ocrUnavailable"].exists
                || app.staticTexts["capture.ocrFailed"].exists
        }, object: app)
        XCTAssertEqual(XCTWaiter.wait(for: [ocrFinished], timeout: 10), .completed,
                       app.debugDescription)
        XCTAssertTrue(app.buttons["capture.enterManually"].exists)
        app.buttons["capture.enterManually"].tap()
        app.scrollViews.firstMatch.swipeUp()
        XCTAssertTrue(app.staticTexts["capture.manualDraftTitle"].waitForExistence(timeout: 5),
                      app.debugDescription)
        XCTAssertTrue(app.textFields["capture.manualKorean"].exists, app.debugDescription)
        XCTAssertTrue(app.textFields["capture.manualMeaning"].exists, app.debugDescription)
        app.buttons["capture.manualCategory"].tap()
        XCTAssertTrue(app.buttons["Transport"].waitForExistence(timeout: 5),
                      app.debugDescription)
        app.buttons["Transport"].tap()
        XCTAssertTrue(app.buttons["capture.manualCategory"].label.contains("Transport"))
        XCTAssertTrue(app.buttons["capture.analyze"].exists)
        app.buttons["capture.discard"].tap()
        XCTAssertTrue(app.staticTexts["capture.title"].waitForExistence(timeout: 5))
    }

    func testManualSignSaveAppearsInMySignsAndSurvivesRelaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["tab.capture"].tap()
        app.buttons["capture.choosePhoto"].tap()
        let firstPhoto = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
        XCTAssertTrue(firstPhoto.waitForExistence(timeout: 10))
        firstPhoto.tap()
        let add = app.buttons["Add"]
        if add.exists { add.tap() }
        XCTAssertTrue(app.staticTexts["capture.previewTitle"].waitForExistence(timeout: 10))
        app.scrollViews.firstMatch.swipeUp()
        app.buttons["capture.enterManually"].tap()
        app.scrollViews.firstMatch.swipeUp()
        app.buttons["capture.saveSign"].tap()
        XCTAssertTrue(app.staticTexts["capture.saveError"].waitForExistence(timeout: 5))

        let korean = app.textFields["capture.manualKorean"]
        XCTAssertTrue(korean.exists)
        korean.tap()
        korean.typeText("출구")
        let meaning = app.textFields["capture.manualMeaning"]
        meaning.tap()
        meaning.typeText("Exit")
        app.scrollViews.firstMatch.swipeUp()
        app.buttons["capture.manualCategory"].tap()
        app.buttons["Transport"].tap()
        app.buttons["capture.saveSign"].tap()
        XCTAssertTrue(app.staticTexts["mySigns.title"].waitForExistence(timeout: 10),
                      app.debugDescription)
        XCTAssertTrue(app.staticTexts["1 sign collected"].exists)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'mySigns.card.'"))
            .firstMatch.exists)

        app.terminate()
        app.launchArguments = []
        app.launch()
        app.buttons["tab.mySigns"].tap()
        XCTAssertTrue(app.staticTexts["1 sign collected"].waitForExistence(timeout: 5))
        app.buttons["tab.learn"].tap()
        app.buttons["home.focus.all"].tap()
        XCTAssertEqual(app.staticTexts["home.selectedCount"].label, "146 signs")
        app.buttons["tab.mySigns"].tap()
        app.buttons["mySigns.practice"].tap()
        XCTAssertTrue(app.staticTexts["sessionSetup.title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["sessionSetup.choice.1"].exists)
        XCTAssertTrue(app.buttons["sessionSetup.choice.1"].label.contains("All available (1 sign)"))
        app.buttons["shell.dismiss"].tap()
        let personalCard = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'mySigns.card.'")).firstMatch
        personalCard.tap()
        app.buttons["mySigns.delete"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        app.alerts.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts["Exit"].exists)
        app.buttons["mySigns.delete"].tap()
        app.alerts.buttons["Delete sign"].tap()
        XCTAssertTrue(app.staticTexts["Your collection starts outside."].waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        app.buttons["tab.mySigns"].tap()
        XCTAssertTrue(app.staticTexts["Your collection starts outside."].waitForExistence(timeout: 5))
    }

    func testAISuggestionCanBeEditedAndOtherLanguageRemainsAIDraft() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-ui-testing-analysis-success"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["tab.capture"].tap()
        app.buttons["capture.choosePhoto"].tap()
        let firstPhoto = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
        XCTAssertTrue(firstPhoto.waitForExistence(timeout: 10))
        firstPhoto.tap()
        let add = app.buttons["Add"]
        if add.exists { add.tap() }
        XCTAssertTrue(app.staticTexts["capture.previewTitle"].waitForExistence(timeout: 10))
        app.scrollViews.firstMatch.swipeUp()
        app.switches["capture.analysisConsent"].tap()
        app.buttons["capture.analyze"].tap()
        XCTAssertTrue(app.staticTexts["capture.analysisResult"].waitForExistence(timeout: 10))
        app.scrollViews.firstMatch.swipeUp()
        let meaning = app.textFields["capture.manualMeaning"]
        XCTAssertEqual(meaning.value as? String, "Exit")
        meaning.tap()
        meaning.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "Way out")
        app.buttons["capture.saveSign"].tap()
        XCTAssertTrue(app.staticTexts["mySigns.title"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Way out"].exists)
        app.buttons["tab.settings"].tap()
        app.buttons["settings.language.ja"].tap()
        app.buttons["tab.mySigns"].tap()
        XCTAssertTrue(app.staticTexts["AIの下書き・利用前に確認"].waitForExistence(timeout: 5))
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'mySigns.card.'"))
            .firstMatch.tap()
        app.buttons["mySigns.edit"].tap()
        let japaneseMeaning = app.textFields["mySigns.meaningInput"]
        XCTAssertTrue(japaneseMeaning.waitForExistence(timeout: 5))
        japaneseMeaning.tap()
        japaneseMeaning.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue,
                                         count: (japaneseMeaning.value as? String ?? "").count) + "出口")
        app.scrollViews.firstMatch.swipeUp()
        app.buttons["mySigns.saveChanges"].tap()
        XCTAssertTrue(app.staticTexts["出口"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["AIの下書き・利用前に確認"].exists)
    }

    func testUnclassifiedSignDoesNotPrefillAnInventedBusinessType() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-ui-testing-analysis-unknown"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["tab.capture"].tap()
        app.buttons["capture.choosePhoto"].tap()
        let firstPhoto = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
        XCTAssertTrue(firstPhoto.waitForExistence(timeout: 10))
        firstPhoto.tap()
        let add = app.buttons["Add"]
        if add.exists { add.tap() }
        XCTAssertTrue(app.staticTexts["capture.previewTitle"].waitForExistence(timeout: 10))
        app.scrollViews.firstMatch.swipeUp()
        app.switches["capture.analysisConsent"].tap()
        app.buttons["capture.analyze"].tap()
        XCTAssertTrue(app.staticTexts["capture.analysisResult"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["capture.placeType"].exists)
        XCTAssertTrue(app.staticTexts["capture.analysisUncertain"].exists)
        XCTAssertEqual(app.textFields["capture.manualKorean"].value as? String, "HANJUNGSUN")
        app.scrollViews.firstMatch.swipeUp()
        app.buttons["capture.saveSign"].tap()
        XCTAssertTrue(app.staticTexts["capture.saveError"].waitForExistence(timeout: 5))
    }

    #if LIVE_DEMO
    func testLiveLocalPhotoAnalysisShowsBusinessType() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["tab.capture"].tap()
        app.buttons["capture.choosePhoto"].tap()
        let firstPhoto = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
        XCTAssertTrue(firstPhoto.waitForExistence(timeout: 10))
        firstPhoto.tap()
        let add = app.buttons["Add"]
        if add.exists { add.tap() }
        XCTAssertTrue(app.staticTexts["capture.previewTitle"].waitForExistence(timeout: 10))
        app.scrollViews.firstMatch.swipeUp()
        app.switches["capture.analysisConsent"].tap()
        app.buttons["capture.analyze"].tap()
        XCTAssertTrue(app.staticTexts["capture.analysisResult"].waitForExistence(timeout: 90),
                      app.debugDescription)
        XCTAssertTrue(app.staticTexts["capture.placeType"].exists, app.debugDescription)
        XCTAssertFalse(app.staticTexts["capture.analysisError"].exists)
    }
    #endif

    func testCancelingPhotoPickerReturnsToCaptureWithoutPreview() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["tab.capture"].tap()
        app.buttons["capture.choosePhoto"].tap()
        XCTAssertTrue(app.images.matching(identifier: "PXGGridLayout-Info")
            .firstMatch.waitForExistence(timeout: 10))
        let cancel = app.buttons.matching(NSPredicate(format: "label == %@ OR label == %@",
                                                     "Cancel", "취소")).firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 5), app.debugDescription)
        cancel.tap()
        XCTAssertTrue(app.staticTexts["capture.title"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["capture.previewTitle"].exists)
    }

    func testMySignsEmptyStateOpensCapture() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["tab.mySigns"].tap()
        XCTAssertTrue(app.staticTexts["mySigns.title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Your collection starts outside."].exists)
        app.buttons["mySigns.capture"].tap()
        XCTAssertTrue(app.staticTexts["capture.title"].waitForExistence(timeout: 5))
    }

    func testUnfinishedPhotoDraftIsDiscardedWhenAppRelaunches() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["tab.capture"].tap()
        app.buttons["capture.choosePhoto"].tap()
        let firstPhoto = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
        XCTAssertTrue(firstPhoto.waitForExistence(timeout: 10))
        firstPhoto.tap()
        let add = app.buttons["Add"]
        if add.exists { add.tap() }
        XCTAssertTrue(app.staticTexts["capture.previewTitle"].waitForExistence(timeout: 10))
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["tab.capture"].waitForExistence(timeout: 5))
        app.buttons["tab.capture"].tap()
        XCTAssertTrue(app.staticTexts["capture.title"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["capture.previewTitle"].exists)
    }

    func testRightSwipeOnFinalCardCompletesSession() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        app.buttons["onboarding.start"].tap()
        app.buttons["home.practice"].tap()
        XCTAssertTrue(app.buttons["sessionSetup.start"].waitForExistence(timeout: 5))
        app.buttons["sessionSetup.start"].tap()
        for position in 2...10 {
            let known = app.buttons["study.action.known"]
            XCTAssertTrue(known.waitForExistence(timeout: 5))
            known.tap()
            let next = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "label == %@", "Sign \(position) of 10"),
                object: app.staticTexts["session.currentProgress"]
            )
            XCTAssertEqual(XCTWaiter.wait(for: [next], timeout: 5), .completed)
        }
        let photo = app.images["study.photo.current"]
        XCTAssertTrue(photo.waitForExistence(timeout: 5))
        let start = photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 180, dy: 0)))
        XCTAssertTrue(app.staticTexts["Session complete"].waitForExistence(timeout: 5))
        app.buttons["shell.dismiss"].tap()
        XCTAssertFalse(app.buttons["home.resume"].exists)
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

    func testLargeTextCanStartAndAnswerWithoutSwiping() {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ui-testing-reset", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["onboarding.start"].isHittable)
        app.buttons["onboarding.start"].tap()
        XCTAssertTrue(app.buttons["home.focus.must_know"].waitForExistence(timeout: 5))
        scrollHomeTo(app.buttons["home.focus.must_know"], in: app)
        XCTAssertTrue(app.buttons["home.practice"].isHittable)
        app.buttons["home.practice"].tap()
        XCTAssertTrue(app.buttons["sessionSetup.start"].waitForExistence(timeout: 5))
        app.buttons["sessionSetup.start"].tap()
        XCTAssertTrue(app.buttons["study.action.review"].waitForExistence(timeout: 5))
        let progress = app.descendants(matching: .any)["study.progressBar"]
        XCTAssertEqual(progress.label, "Study progress")
        XCTAssertEqual(progress.value as? String, "0%")
        XCTAssertTrue(app.buttons["study.action.review"].isHittable)
        XCTAssertTrue(app.buttons["study.action.known"].isHittable)
        app.buttons["study.action.review"].tap()
        XCTAssertTrue(app.buttons["explanation.advance"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["explanation.advance"].isHittable)
        app.buttons["explanation.advance"].tap()
        XCTAssertTrue(app.buttons["study.action.known"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["study.action.known"].isHittable)
    }

    func testDefaultMustKnowSessionCanFinishWithButtonsOnly() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        app.buttons["onboarding.start"].tap()
        app.buttons["home.practice"].tap()
        app.buttons["sessionSetup.start"].tap()

        let position = app.staticTexts["session.currentProgress"]
        for index in 1...10 {
            let current = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "label == %@", "Sign \(index) of 10"), object: position
            )
            XCTAssertEqual(XCTWaiter.wait(for: [current], timeout: 5), .completed)
            let known = app.buttons["study.action.known"]
            XCTAssertTrue(known.isHittable)
            known.tap()
        }
        XCTAssertTrue(app.staticTexts["summary.title"].waitForExistence(timeout: 5))
    }

    private func scrollHomeTo(_ target: XCUIElement, in app: XCUIApplication) {
        let scroll = app.scrollViews["home.scroll"]
        XCTAssertTrue(scroll.exists)
        for _ in 0..<12 {
            let top = scroll.frame.minY + 8
            let bottom = min(scroll.frame.maxY, app.buttons["home.practice"].frame.minY) - 8
            if target.frame.minY >= top, target.frame.maxY <= bottom, target.isHittable {
                return
            }
            let upper = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.18))
            let lower = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.68))
            if target.frame.minY < top { upper.press(forDuration: 0.05, thenDragTo: lower) }
            else { lower.press(forDuration: 0.05, thenDragTo: upper) }
        }
        XCTFail("Home control is not visible after scrolling: \(target.identifier)\n\(app.debugDescription)")
    }

    private func attachScreenshot(of app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
