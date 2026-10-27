import Foundation
import XCTest
@testable import SignBySignCore

final class HomeOverviewTests: XCTestCase {
    func testBundledCountsAndSelectedScope() async throws {
        let ports = HomePorts()
        let overview = try await ports.loader.execute()
        XCTAssertEqual(overview.totalCount, 21)
        XCTAssertEqual(overview.count(for: .mustKnow), 8)
        XCTAssertEqual(overview.count(for: .exploreMore), 13)
        XCTAssertEqual(overview.count(for: .allSigns), 21)
        XCTAssertEqual(overview.selectedCount, 8)
        XCTAssertEqual(overview.categoryCount(.transport), 3)
        XCTAssertEqual(overview.categoryCount(.restrooms), 1)
        XCTAssertEqual(overview.visibleCategories, [.transport, .restrooms, .safety, .medical])
    }

    func testSeenAndReviewUseDistinctCurrentCardIDs() async throws {
        let progress: [CardID: LearningProgress] = [
            "bundled-0": LearningProgress(choice: .known, answeredAt: .distantPast),
            "bundled-1": LearningProgress(choice: .unknown, answeredAt: .distantPast),
            "deleted-card": LearningProgress(choice: .unknown, answeredAt: .distantPast)
        ]
        let ports = HomePorts(snapshot: LearningSnapshot(progress: progress))
        let overview = try await ports.loader.execute()
        XCTAssertEqual(overview.seenCount, 2)
        XCTAssertEqual(overview.reviewCount, 1)
    }

    func testPersonalCardRecalculatesTotalsAndItsCategory() async throws {
        let personal = fixtureCard(id: "personal-1", category: .shopping, source: .personal)
        let ports = HomePorts(snapshot: LearningSnapshot(personalCards: [personal]))
        var overview = try await ports.loader.execute()
        XCTAssertEqual(overview.totalCount, 22)
        XCTAssertEqual(overview.count(for: .exploreMore), 14)
        XCTAssertEqual(overview.categoryCount(.shopping), 5)
        XCTAssertEqual(overview.selectedCount, 8)

        try await ports.selector.selectFocus(.allSigns)
        overview = try await ports.loader.execute()
        XCTAssertEqual(overview.selectedCount, 22)
    }

    func testChangingGroupClearsCategoryAndPreservesOtherSettings() async throws {
        let ports = HomePorts()
        try await ports.selector.selectCategory(.transport)
        var overview = try await ports.loader.execute()
        XCTAssertEqual(overview.selectedCategory, .transport)
        XCTAssertEqual(overview.selectedCount, 3)

        try await ports.selector.selectFocus(.exploreMore)
        overview = try await ports.loader.execute()
        XCTAssertNil(overview.selectedCategory)
        XCTAssertEqual(overview.selectedCount, 13)
        let saved = try await ports.preferences.load()
        XCTAssertEqual(saved.appearance, .dark)
        XCTAssertEqual(saved.language, .ja)
        XCTAssertTrue(saved.completedOnboarding)
    }

    func testCategoryOutsideCurrentGroupIsRejectedWithoutWriting() async throws {
        let ports = HomePorts()
        do {
            try await ports.selector.selectCategory(.shopping)
            XCTFail("Expected invalid selection")
        } catch {
            XCTAssertEqual(error as? HomeSelectionError, .categoryOutsideFocus)
        }
        let saved = try await ports.preferences.load()
        XCTAssertNil(saved.selectedCategory)
        XCTAssertEqual(saved.selectedFocus, .mustKnow)
    }

    func testFailedPreferenceWriteKeepsPreviousSelection() async throws {
        let ports = HomePorts(failPreferenceWrite: true)
        do {
            try await ports.selector.selectFocus(.exploreMore)
            XCTFail("Expected write failure")
        } catch {
            XCTAssertTrue(error is FixtureError)
        }
        let saved = try await ports.preferences.load()
        XCTAssertEqual(saved.selectedFocus, .mustKnow)
    }

    func testCatalogFailureCannotBeDisplayedAsEmptyHome() async {
        let loader = LoadHomeOverview(
            catalog: FailingCatalog(), learning: FixtureLearning(snapshot: LearningSnapshot()),
            preferences: FixturePreferences(value: AppPreferences(), failWrite: false)
        )
        do {
            _ = try await loader.execute()
            XCTFail("Expected catalog error")
        } catch {
            XCTAssertTrue(error is FixtureError)
        }
    }
}

private enum FixtureError: Error { case writeFailed, catalogUnavailable }

private struct HomePorts {
    let preferences: FixturePreferences
    let loader: LoadHomeOverview
    let selector: SelectHomeScope

    init(snapshot: LearningSnapshot = LearningSnapshot(), failPreferenceWrite: Bool = false) {
        let preferences = FixturePreferences(
            value: AppPreferences(language: .ja, appearance: .dark, completedOnboarding: true),
            failWrite: failPreferenceWrite
        )
        self.preferences = preferences
        loader = LoadHomeOverview(
            catalog: FixtureCatalog(cards: fixtureCards()),
            learning: FixtureLearning(snapshot: snapshot), preferences: preferences
        )
        selector = SelectHomeScope(preferences: preferences)
    }
}

private actor FixturePreferences: PreferencesRepository {
    private var value: AppPreferences
    private let failWrite: Bool
    init(value: AppPreferences, failWrite: Bool) { self.value = value; self.failWrite = failWrite }
    func load() throws -> AppPreferences { value }
    func replace(with preferences: AppPreferences) throws {
        if failWrite { throw FixtureError.writeFailed }
        value = preferences
    }
}

private struct FixtureCatalog: CatalogRepository {
    let cards: [SignCard]
    func loadBundledCards() async throws -> [SignCard] { cards }
}

private struct FailingCatalog: CatalogRepository {
    func loadBundledCards() async throws -> [SignCard] { throw FixtureError.catalogUnavailable }
}

private actor FixtureLearning: LearningRepository {
    private var snapshot: LearningSnapshot
    init(snapshot: LearningSnapshot) { self.snapshot = snapshot }
    func load() throws -> LearningSnapshot { snapshot }
    func replace(with snapshot: LearningSnapshot) throws { self.snapshot = snapshot }
}

private func fixtureCards() -> [SignCard] {
    let categories: [SignCategory] = [
        .transport, .transport, .transport, .restrooms,
        .safety, .safety, .safety, .medical,
        .restaurants, .restaurants, .cafes, .cafes,
        .shopping, .shopping, .shopping, .shopping,
        .sights, .sights, .sights, .stay, .stay
    ]
    return categories.enumerated().map { index, category in
        fixtureCard(id: "bundled-\(index)", category: category, source: .bundled)
    }
}

private func fixtureCard(id: String, category: SignCategory, source: CardSource) -> SignCard {
    SignCard(id: id, korean: "간판", category: category,
             photo: .bundled("signs/exit.jpg"), audio: .synthesizedKorean,
             meanings: [:], source: source, ordinal: nil)
}
