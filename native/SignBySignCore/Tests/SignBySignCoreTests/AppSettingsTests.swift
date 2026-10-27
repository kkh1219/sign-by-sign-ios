import Foundation
import XCTest
@testable import SignBySignCore

final class AppSettingsTests: XCTestCase {
    func testLanguageThemeAndAutoplayUpdatePreserveOtherPreferences() async throws {
        let initial = AppPreferences(language: .en, appearance: .light, autoPlay: false,
                                     completedOnboarding: true, selectedFocus: .allSigns,
                                     selectedCategory: .cafes)
        let repository = SettingsPreferences(initial)
        let changes = ChangeAppSettings(preferences: repository)
        let japanese = try await changes.setLanguage(.ja)
        XCTAssertEqual(japanese.language, .ja)
        let dark = try await changes.setAppearance(.dark)
        XCTAssertEqual(dark.appearance, .dark)
        let autoplay = try await changes.setAutoPlay(true)
        XCTAssertTrue(autoplay.autoPlay)
        let saved = try await repository.load()
        XCTAssertTrue(saved.completedOnboarding)
        XCTAssertEqual(saved.selectedFocus, .allSigns)
        XCTAssertEqual(saved.selectedCategory, .cafes)
        XCTAssertEqual(saved.language, .ja)
        XCTAssertEqual(saved.appearance, .dark)
    }

    func testFailedSettingsWriteDoesNotPublishNewState() async throws {
        let repository = SettingsPreferences(.init(), failWrite: true)
        do {
            _ = try await ChangeAppSettings(preferences: repository).setAppearance(.dark)
            XCTFail("Expected write failure")
        } catch { XCTAssertTrue(error is SettingsWriteError) }
        let saved = try await repository.load()
        XCTAssertEqual(saved.appearance, .light)
    }

    func testPaletteChangePersistsWithoutChangingAppearanceOrOtherSettings() async throws {
        let repository = SettingsPreferences(.init(appearance: .dark, selectedCategory: .medical))
        let updated = try await ChangeAppSettings(preferences: repository).setPalette(.mint)
        XCTAssertEqual(updated.palette, .mint)
        XCTAssertEqual(updated.appearance, .dark)
        XCTAssertEqual(updated.selectedCategory, .medical)
        let saved = await repository.load()
        XCTAssertEqual(saved, updated)
    }

    func testPreferencesSavedBeforePalettesDefaultToPink() throws {
        let existing = AppPreferences(appearance: .dark)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(existing)) as? [String: Any])
        json.removeValue(forKey: "palette")
        let restored = try JSONDecoder().decode(AppPreferences.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(restored.palette, .pink)
        XCTAssertEqual(restored.appearance, .dark)
    }

    func testResetErasesOnlyLearningHistoryAndKeepsPersonalCards() async throws {
        let card = SignCard(id: "mine", korean: "내 간판", category: .shopping,
                            photo: .personal("mine.jpg"), audio: .synthesizedKorean,
                            meanings: [:], source: .personal, ordinal: nil)
        let session = try StudySession(id: UUID(), mode: .general, cardIDs: ["a"])
        let summary = try SessionSummary(completed: 1, known: 0, unknown: 1)
        let learning = SettingsLearning(.init(
            personalCards: [card],
            progress: ["a": .init(choice: .unknown, answeredAt: .now)],
            activeSession: session, lastSummary: summary
        ))
        try await ResetLearningHistory(learning: learning).execute()
        let saved = try await learning.load()
        XCTAssertEqual(saved.personalCards, [card])
        XCTAssertTrue(saved.progress.isEmpty)
        XCTAssertNil(saved.activeSession)
        XCTAssertNil(saved.lastSummary)
    }
}

private actor SettingsPreferences: PreferencesRepository {
    private var value: AppPreferences
    private let failWrite: Bool
    init(_ value: AppPreferences, failWrite: Bool = false) {
        self.value = value
        self.failWrite = failWrite
    }
    func load() -> AppPreferences { value }
    func replace(with preferences: AppPreferences) throws {
        if failWrite { throw SettingsWriteError.failed }
        value = preferences
    }
}

private actor SettingsLearning: LearningRepository {
    private var value: LearningSnapshot
    init(_ value: LearningSnapshot) { self.value = value }
    func load() -> LearningSnapshot { value }
    func replace(with snapshot: LearningSnapshot) { value = snapshot }
}

private enum SettingsWriteError: Error { case failed }
