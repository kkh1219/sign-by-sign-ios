import Foundation
import XCTest
@testable import SignBySignCore

final class ExplanationFlowTests: XCTestCase {
    func testChangeChoiceUpdatesLatestReviewStateWithoutLeavingExplanation() async throws {
        let current = try explanationSession(["a", "b"])
        let ports = ExplanationPorts(session: current)
        let changed = try await ports.actions.changeChoice(expected: current, to: .known)
        XCTAssertEqual(changed.phase, .explanation)
        XCTAssertEqual(changed.index, 0)
        XCTAssertEqual(changed.responses["a"], .known)
        let saved = try await ports.learning.load()
        XCTAssertEqual(saved.activeSession, changed)
        XCTAssertEqual(saved.progress["a"]?.choice, .known)
        XCTAssertFalse(saved.progress["a"]?.needsReview ?? true)
    }

    func testNextAndFinalFinishUseFinalChoiceForSummary() async throws {
        let current = try explanationSession(["a", "b"])
        let ports = ExplanationPorts(session: current)
        let next = try await ports.actions.advance(expected: current)
        guard case .nextCard(let nextSession) = next else { return XCTFail("Expected next") }
        XCTAssertEqual(nextSession.index, 1)
        XCTAssertEqual(nextSession.phase, .card)

        let last = try explanationSession(["a"], responses: ["a": .unknown])
        let finalPorts = ExplanationPorts(session: last)
        let changed = try await finalPorts.actions.changeChoice(expected: last, to: .known)
        let finished = try await finalPorts.actions.advance(expected: changed)
        guard case .completed(let summary) = finished else { return XCTFail("Expected finish") }
        XCTAssertEqual(summary, try SessionSummary(completed: 1, known: 1, unknown: 0))
        let saved = try await finalPorts.learning.load()
        XCTAssertNil(saved.activeSession)
        XCTAssertEqual(saved.lastSummary, summary)
    }

    func testFailedWriteLeavesChoiceAndExplanationUnchanged() async throws {
        let current = try explanationSession(["a", "b"])
        let ports = ExplanationPorts(session: current, failWrite: true)
        do {
            _ = try await ports.actions.changeChoice(expected: current, to: .known)
            XCTFail("Expected write failure")
        } catch { XCTAssertTrue(error is ExplanationWriteError) }
        do {
            _ = try await ports.actions.advance(expected: current)
            XCTFail("Expected write failure")
        } catch { XCTAssertTrue(error is ExplanationWriteError) }
        let saved = try await ports.learning.load()
        XCTAssertEqual(saved.activeSession, current)
        XCTAssertEqual(saved.progress["a"]?.choice, .unknown)
    }

    func testAutoPlayClaimIsSavedOnceAndRespectsPreference() async throws {
        let current = try explanationSession(["a"])
        let ports = ExplanationPorts(session: current, autoPlay: true)
        let claimed = try await ports.actions.claimAutoPlay(expected: current)
        XCTAssertEqual(claimed?.autoPlayedIDs, ["a"])
        let repeated = try await ports.actions.claimAutoPlay(expected: claimed!)
        XCTAssertNil(repeated)
        let saved = try await ports.learning.load()
        XCTAssertEqual(saved.activeSession?.autoPlayedIDs, ["a"])

        let off = ExplanationPorts(session: current, autoPlay: false)
        let notClaimed = try await off.actions.claimAutoPlay(expected: current)
        XCTAssertNil(notClaimed)
    }

    func testReadOnlyExplanationHasNoSessionMutationOrAutoPlay() async throws {
        let ports = ExplanationPorts(session: nil)
        let content = try await ports.loader.execute(mode: .readOnly("a"))
        XCTAssertEqual(content.card.id, "a")
        XCTAssertEqual(content.language, .ja)
        XCTAssertEqual(content.meaning?.meaning, "出口")
        XCTAssertFalse(content.canChangeChoice)
        XCTAssertFalse(content.shouldAutoPlay)
        let saved = try await ports.learning.load()
        XCTAssertNil(saved.activeSession)
    }

    func testSessionExplanationLoadsCurrentChoiceAndMeaning() async throws {
        let current = try explanationSession(["a"])
        let ports = ExplanationPorts(session: current, autoPlay: true)
        let content = try await ports.loader.execute(mode: .session(current))
        XCTAssertEqual(content.choice, .unknown)
        XCTAssertEqual(content.meaning?.meaning, "出口")
        XCTAssertTrue(content.canChangeChoice)
        XCTAssertTrue(content.shouldAutoPlay)
    }

    func testUpSwipeRequiresDistanceDirectionAndStartNearBottom() {
        let policy = ExplanationSwipePolicy()
        XCTAssertFalse(policy.shouldAdvance(horizontal: 0, vertical: -89, startedNearBottom: true))
        XCTAssertFalse(policy.shouldAdvance(horizontal: 90, vertical: -120, startedNearBottom: true))
        XCTAssertFalse(policy.shouldAdvance(horizontal: 0, vertical: 120, startedNearBottom: true))
        XCTAssertFalse(policy.shouldAdvance(horizontal: 0, vertical: -130, startedNearBottom: false))
        XCTAssertTrue(policy.shouldAdvance(horizontal: 10, vertical: -130, startedNearBottom: true))
    }
}

private struct ExplanationPorts {
    let learning: ExplanationLearning
    let loader: LoadExplanation
    let actions: ExplanationActions

    init(session: StudySession?, failWrite: Bool = false, autoPlay: Bool = false) {
        let learning = ExplanationLearning(
            LearningSnapshot(progress: session == nil ? [:] : ["a": .init(choice: .unknown, answeredAt: .distantPast)],
                             activeSession: session), failWrite: failWrite
        )
        let preferences = ExplanationPreferences(autoPlay: autoPlay)
        self.learning = learning
        let catalog = ExplanationCatalog()
        loader = LoadExplanation(catalog: catalog, learning: learning, preferences: preferences)
        actions = ExplanationActions(learning: learning, preferences: preferences, clock: ExplanationClock())
    }
}

private struct ExplanationCatalog: CatalogRepository {
    func loadBundledCards() async throws -> [SignCard] {
        [SignCard(id: "a", korean: "출구", category: .transport, photo: .bundled("signs/exit.jpg"),
                  audio: .synthesizedKorean,
                  meanings: [.ja: LocalizedMeaning(meaning: "出口", context: "駅で見かけます。", status: .curated)],
                  source: .bundled, ordinal: 1)]
    }
}

private actor ExplanationLearning: LearningRepository {
    private var snapshot: LearningSnapshot
    private let failWrite: Bool
    init(_ snapshot: LearningSnapshot, failWrite: Bool) { self.snapshot = snapshot; self.failWrite = failWrite }
    func load() throws -> LearningSnapshot { snapshot }
    func replace(with snapshot: LearningSnapshot) throws {
        if failWrite { throw ExplanationWriteError.failed }
        self.snapshot = snapshot
    }
}

private enum ExplanationWriteError: Error { case failed }

private struct ExplanationPreferences: PreferencesRepository {
    let autoPlay: Bool
    func load() async throws -> AppPreferences { AppPreferences(language: .ja, autoPlay: autoPlay) }
    func replace(with preferences: AppPreferences) async throws {}
}

private struct ExplanationClock: Clock { func now() -> Date { Date(timeIntervalSince1970: 55) } }

private func explanationSession(_ ids: [CardID], responses: [CardID: StudyChoice] = ["a": .unknown]) throws -> StudySession {
    try StudySession(id: UUID(), mode: .general, cardIDs: ids,
                     phase: .explanation, responses: responses)
}
