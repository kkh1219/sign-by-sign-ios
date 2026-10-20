import Foundation
import XCTest
@testable import SignBySignCore

final class StudyCardPresentationTests: XCTestCase {
    func testSwipeRequiresLongMostlyHorizontalMovement() {
        let policy = CardSwipePolicy()
        XCTAssertNil(policy.decision(horizontal: 81, vertical: 0))
        XCTAssertNil(policy.decision(horizontal: 100, vertical: 100))
        XCTAssertNil(policy.decision(horizontal: 0, vertical: -150))
        XCTAssertEqual(policy.decision(horizontal: -82, vertical: 20), .review)
        XCTAssertEqual(policy.decision(horizontal: 82, vertical: -20), .known)
        XCTAssertNil(policy.preview(horizontal: 24, vertical: 0))
        XCTAssertEqual(policy.preview(horizontal: -26, vertical: 0), .review)
    }

    func testDeckShowsOnlyNextTwoPhotosAndNoneAfterLast() async throws {
        let cards = (0..<4).map { card("c\($0)") }
        let loader = LoadStudyDeck(catalog: TestCatalog(cards), learning: TestLearning(),
                                   preferences: TestPreferences())
        let first = try await loader.execute(session: session(cards.map(\.id), index: 0))
        XCTAssertEqual(first.current.id, "c0")
        XCTAssertEqual(first.next.map(\.id), ["c1", "c2"])
        XCTAssertEqual(first.position, 1)
        XCTAssertEqual(first.total, 4)
        XCTAssertEqual(first.language, .ja)
        let last = try await loader.execute(session: session(cards.map(\.id), index: 3))
        XCTAssertEqual(last.current.id, "c3")
        XCTAssertTrue(last.next.isEmpty)
    }

    func testMissingCurrentOrNextPhotoCardFailsWithoutPartialDeck() async throws {
        let loader = LoadStudyDeck(catalog: TestCatalog([card("c0")]), learning: TestLearning(),
                                   preferences: TestPreferences())
        do {
            _ = try await loader.execute(session: session(["c0", "missing"], index: 0))
            XCTFail("Expected missing card")
        } catch { XCTAssertEqual(error as? StudyDeckError, .missingCard("missing")) }
    }
}

private struct TestCatalog: CatalogRepository {
    let cards: [SignCard]
    init(_ cards: [SignCard]) { self.cards = cards }
    func loadBundledCards() async throws -> [SignCard] { cards }
}

private struct TestLearning: LearningRepository {
    func load() async throws -> LearningSnapshot { .init() }
    func replace(with snapshot: LearningSnapshot) async throws {}
}

private struct TestPreferences: PreferencesRepository {
    func load() async throws -> AppPreferences { AppPreferences(language: .ja) }
    func replace(with preferences: AppPreferences) async throws {}
}

private func card(_ id: CardID) -> SignCard {
    SignCard(id: id, korean: "간판", category: .transport, photo: .bundled("signs/\(id).jpg"),
             audio: .synthesizedKorean, meanings: [:], source: .bundled, ordinal: nil)
}

private func session(_ ids: [CardID], index: Int) throws -> StudySession {
    let responses = Dictionary(uniqueKeysWithValues: ids.prefix(index).map { ($0, StudyChoice.known) })
    return try StudySession(id: UUID(), mode: .general, cardIDs: ids, index: index, responses: responses)
}
