import Foundation
import XCTest
@testable import SignBySignCore

final class CompletionReviewTests: XCTestCase {
    func testCompletionKeepsOnlyFinalUnknownCardsInSessionOrderCappedAtFive() async throws {
        let ids = (1...7).map { "c\($0)" }
        var responses = Dictionary(uniqueKeysWithValues: ids.map { ($0, StudyChoice.unknown) })
        responses["c2"] = .known
        let session = try StudySession(id: UUID(), mode: .general, cardIDs: ids,
                                       index: 6, phase: .explanation, responses: responses)
        let learning = ReviewLearning(.init(activeSession: session))
        let result = try await ExplanationActions(learning: learning, preferences: ReviewPreferences(),
                                                   clock: ReviewClock()).advance(expected: session)
        guard case .completed(let summary) = result else { return XCTFail("Expected completion") }
        XCTAssertEqual(summary.known + summary.unknown, summary.completed)
        XCTAssertEqual(summary.reviewCardIDs, ["c1", "c3", "c4", "c5", "c6"])
        let saved = await learning.load()
        XCTAssertEqual(saved.lastSummary, summary)
    }

    func testReviewUsesLatestUnknownOnlyOldestFirstAndLocalizedMeaning() async throws {
        let progress: [CardID: LearningProgress] = [
            "a": .init(choice: .unknown, answeredAt: Date(timeIntervalSince1970: 3)),
            "b": .init(choice: .known, answeredAt: Date(timeIntervalSince1970: 1)),
            "c": .init(choice: .unknown, answeredAt: Date(timeIntervalSince1970: 2))
        ]
        let ports = ReviewPorts(snapshot: .init(progress: progress))
        let overview = try await ports.loadReview.execute()
        XCTAssertEqual(overview.items.map(\.card.id), ["c", "a"])
        XCTAssertEqual(overview.items.map { $0.meaning?.meaning }, ["C in Japan", "A in Japan"])
    }

    func testChangedKnownCardLeavesReviewAndEmptyStateHasNoItems() async throws {
        let ports = ReviewPorts(snapshot: .init(progress: [
            "a": .init(choice: .known, answeredAt: .now)
        ]))
        let overview = try await ports.loadReview.execute()
        XCTAssertTrue(overview.items.isEmpty)
    }

    func testCompletionPreviewUsesSavedSessionIDsRatherThanCurrentReviewCollection() async throws {
        let summary = try SessionSummary(completed: 2, known: 1, unknown: 1, reviewCardIDs: ["a"])
        let ports = ReviewPorts(snapshot: .init(
            progress: ["c": .init(choice: .unknown, answeredAt: .now)], lastSummary: summary
        ))
        let overview = try await ports.loadCompletion.execute()
        XCTAssertEqual(overview?.summary, summary)
        XCTAssertEqual(overview?.previewCards.map(\.id), ["a"])
    }

    func testDuplicateCardIDDoesNotCrashCompletionOrRepeatReviewRows() async throws {
        let duplicate = SignCard(id: "a", korean: "중복", category: .shopping,
                                 photo: .personal("photos/a.jpg"), audio: .synthesizedKorean,
                                 meanings: [:], source: .personal, ordinal: nil)
        let summary = try SessionSummary(completed: 1, known: 0, unknown: 1, reviewCardIDs: ["a"])
        let ports = ReviewPorts(snapshot: .init(
            personalCards: [duplicate],
            progress: ["a": .init(choice: .unknown, answeredAt: .now)],
            lastSummary: summary
        ))
        let completion = try await ports.loadCompletion.execute()
        let review = try await ports.loadReview.execute()
        XCTAssertEqual(completion?.previewCards.map(\.id), ["a"])
        XCTAssertEqual(review.items.map(\.card.id), ["a"])
    }

    func testLegacySummaryWithoutPreviewIDsStillDecodes() throws {
        let data = Data(#"{"completed":2,"known":1,"unknown":1}"#.utf8)
        let summary = try JSONDecoder().decode(SessionSummary.self, from: data)
        XCTAssertEqual(summary.reviewCardIDs, [])
        XCTAssertEqual(summary.unknown, 1)
    }
}

private struct ReviewPorts {
    let loadReview: LoadReviewOverview
    let loadCompletion: LoadCompletionOverview
    init(snapshot: LearningSnapshot) {
        let learning = ReviewLearning(snapshot)
        let catalog = ReviewCatalog()
        let preferences = ReviewPreferences()
        loadReview = LoadReviewOverview(catalog: catalog, learning: learning, preferences: preferences)
        loadCompletion = LoadCompletionOverview(catalog: catalog, learning: learning)
    }
}

private actor ReviewLearning: LearningRepository {
    private var snapshot: LearningSnapshot
    init(_ snapshot: LearningSnapshot) { self.snapshot = snapshot }
    func load() -> LearningSnapshot { snapshot }
    func replace(with snapshot: LearningSnapshot) { self.snapshot = snapshot }
}

private struct ReviewCatalog: CatalogRepository {
    func loadBundledCards() -> [SignCard] {
        ["a", "b", "c"].map { id in
            SignCard(id: id, korean: "간판 \(id)", category: .transport,
                     photo: .bundled("signs/\(id).jpg"), audio: .synthesizedKorean,
                     meanings: [.ja: .init(meaning: "\(id.uppercased()) in Japan", context: "駅で使います。", status: .curated)],
                     source: .bundled, ordinal: nil)
        }
    }
}

private struct ReviewPreferences: PreferencesRepository {
    func load() -> AppPreferences { AppPreferences(language: .ja) }
    func replace(with preferences: AppPreferences) {}
}

private struct ReviewClock: Clock { func now() -> Date { .now } }
