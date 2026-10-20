import Foundation
import XCTest
@testable import SignBySignCore

final class SessionSetupTests: XCTestCase {
    func testCountChoicesAtBoundaries() {
        XCTAssertEqual(SessionCountOptions(total: 0).choices, [])
        XCTAssertNil(SessionCountOptions(total: 0).defaultCount)
        XCTAssertEqual(SessionCountOptions(total: 8).choices, [8])
        XCTAssertEqual(SessionCountOptions(total: 8).defaultCount, 8)
        XCTAssertEqual(SessionCountOptions(total: 20).choices, [10, 20])
        XCTAssertEqual(SessionCountOptions(total: 21).choices, [10, 20, 21])
        XCTAssertEqual(SessionCountOptions(total: 21).defaultCount, 10)
    }

    func testGeneralOrdersReviewThenUnseenThenKnownWithinScope() async throws {
        let cards = ["z", "b", "a", "c", "d", "out"].enumerated().map { index, id in
            setupCard(id, category: id == "out" ? .cafes : .transport, ordinal: index)
        }
        let progress: [CardID: LearningProgress] = [
            "z": .init(choice: .known, answeredAt: Date(timeIntervalSince1970: 9)),
            "b": .init(choice: .unknown, answeredAt: Date(timeIntervalSince1970: 2)),
            "a": .init(choice: .unknown, answeredAt: Date(timeIntervalSince1970: 2)),
            "d": .init(choice: .known, answeredAt: Date(timeIntervalSince1970: 1))
        ]
        let ports = SetupPorts(cards: cards, snapshot: .init(progress: progress))
        let setup = try await ports.prepare.execute(mode: .general)
        XCTAssertEqual(setup.cardIDs, ["a", "b", "c", "d", "z"])
        XCTAssertEqual(setup.focus, .mustKnow)
        XCTAssertEqual(setup.countOptions.choices, [5])
    }

    func testReviewAndPersonalOrdering() async throws {
        let personal = [setupCard("p2", category: .cafes), setupCard("p1", category: .transport)]
        let progress: [CardID: LearningProgress] = [
            "p2": .init(choice: .unknown, answeredAt: Date(timeIntervalSince1970: 2)),
            "b": .init(choice: .unknown, answeredAt: Date(timeIntervalSince1970: 1)),
            "a": .init(choice: .known, answeredAt: Date(timeIntervalSince1970: 0))
        ]
        let ports = SetupPorts(cards: [setupCard("a"), setupCard("b")],
                               snapshot: .init(personalCards: personal, progress: progress))
        let review = try await ports.prepare.execute(mode: .review)
        let personalSetup = try await ports.prepare.execute(mode: .personal)
        XCTAssertEqual(review.cardIDs, ["b", "p2"])
        XCTAssertEqual(personalSetup.cardIDs, ["p2", "p1"])
    }

    func testStartPersistsFixedIDsAndScope() async throws {
        let cards = (0..<21).map { setupCard("c\($0)", ordinal: $0) }
        let ports = SetupPorts(cards: cards, focus: .allSigns)
        let setup = try await ports.prepare.execute(mode: .general)
        XCTAssertEqual(setup.countOptions.choices, [10, 20, 21])
        let result = try await ports.start.execute(setup: setup, count: 20)
        guard case .started(let session) = result else { return XCTFail("Expected started") }
        XCTAssertEqual(session.cardIDs, Array(cards.prefix(20)).map(\.id))
        XCTAssertEqual(session.selectedGroup, .allSigns)
        XCTAssertEqual(session.index, 0)
        XCTAssertEqual(session.phase, .card)
        let saved = try await ports.learning.load()
        XCTAssertEqual(saved.activeSession, session)
    }

    func testReplacementNeedsConfirmationAndCancelLeavesSessionAndSelection() async throws {
        let old = try StudySession(id: UUID(), mode: .general, cardIDs: ["old"])
        let ports = SetupPorts(cards: [setupCard("new")], snapshot: .init(activeSession: old))
        let setup = try await ports.prepare.execute(mode: .general)
        let selectedCount = setup.countOptions.defaultCount
        let attempt = try await ports.start.execute(setup: setup, count: 1)
        XCTAssertEqual(attempt, .requiresConfirmation)
        XCTAssertEqual(selectedCount, 1)
        let retained = try await ports.learning.load()
        let retainedWriteCount = await ports.learning.writeCount
        XCTAssertEqual(retained.activeSession, old)
        XCTAssertEqual(retainedWriteCount, 0)
        let confirmed = try await ports.start.execute(setup: setup, count: 1, replaceExisting: true)
        guard case .started(let new) = confirmed else { return XCTFail("Expected replacement") }
        XCTAssertEqual(new.cardIDs, ["new"])
        let replaced = try await ports.learning.load()
        XCTAssertEqual(replaced.activeSession, new)
    }

    func testStaleSelectionAndInvalidCountDoNotReplaceExistingSession() async throws {
        let ports = SetupPorts(cards: (0..<21).map { setupCard("c\($0)") }, focus: .allSigns)
        let setup = try await ports.prepare.execute(mode: .general)
        do {
            _ = try await ports.start.execute(setup: setup, count: 11)
            XCTFail("Expected invalid count")
        } catch { XCTAssertEqual(error as? SessionSetupError, .invalidCount) }
        await ports.catalog.setCards([setupCard("c0")])
        do {
            _ = try await ports.start.execute(setup: setup, count: 20)
            XCTFail("Expected stale selection")
        } catch { XCTAssertEqual(error as? SessionSetupError, .selectionUnavailable) }
        let writeCount = await ports.learning.writeCount
        XCTAssertEqual(writeCount, 0)
    }
}

private struct SetupPorts {
    let catalog: SetupCatalog
    let learning: SetupLearning
    let prepare: PrepareStudySession
    let start: StartStudySession

    init(cards: [SignCard], snapshot: LearningSnapshot = .init(), focus: TravelFocus = .mustKnow) {
        let catalog = SetupCatalog(cards)
        let learning = SetupLearning(snapshot)
        let preferences = SetupPreferences(AppPreferences(selectedFocus: focus))
        self.catalog = catalog
        self.learning = learning
        prepare = PrepareStudySession(catalog: catalog, learning: learning, preferences: preferences)
        start = StartStudySession(catalog: catalog, learning: learning, idGenerator: SetupIDs())
    }
}

private actor SetupCatalog: CatalogRepository {
    private var cards: [SignCard]
    init(_ cards: [SignCard]) { self.cards = cards }
    func loadBundledCards() throws -> [SignCard] { cards }
    func setCards(_ cards: [SignCard]) { self.cards = cards }
}

private actor SetupLearning: LearningRepository {
    private var snapshot: LearningSnapshot
    private(set) var writeCount = 0
    init(_ snapshot: LearningSnapshot) { self.snapshot = snapshot }
    func load() throws -> LearningSnapshot { snapshot }
    func replace(with snapshot: LearningSnapshot) throws { self.snapshot = snapshot; writeCount += 1 }
}

private struct SetupPreferences: PreferencesRepository {
    let value: AppPreferences
    init(_ value: AppPreferences) { self.value = value }
    func load() async throws -> AppPreferences { value }
    func replace(with preferences: AppPreferences) async throws {}
}

private struct SetupIDs: IDGenerator {
    func newID() -> UUID { UUID(uuidString: "00000000-0000-0000-0000-000000000008")! }
}

private func setupCard(_ id: String, category: SignCategory = .transport, ordinal: Int? = nil) -> SignCard {
    SignCard(id: id, korean: "간판", category: category, photo: .bundled("x"),
             audio: .synthesizedKorean, meanings: [:], source: .bundled, ordinal: ordinal)
}
