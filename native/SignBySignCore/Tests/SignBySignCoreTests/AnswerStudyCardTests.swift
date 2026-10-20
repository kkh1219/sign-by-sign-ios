import Foundation
import XCTest
@testable import SignBySignCore

final class AnswerStudyCardTests: XCTestCase {
    func testKnownSavesAndMovesToNextCard() async throws {
        let current = try session(["a", "b"])
        let ports = AnswerPorts(snapshot: .init(activeSession: current))
        let outcome = try await ports.answer.execute(expected: current, choice: .known)
        guard case .nextCard(let next) = outcome else { return XCTFail("Expected next card") }
        XCTAssertEqual(next.index, 1)
        XCTAssertEqual(next.phase, .card)
        XCTAssertEqual(next.responses, ["a": .known])
        let saved = try await ports.learning.load()
        XCTAssertEqual(saved.activeSession, next)
        XCTAssertEqual(saved.progress["a"], LearningProgress(choice: .known, answeredAt: ports.now))
        XCTAssertNil(saved.lastSummary)
    }

    func testUnknownSavesAndOpensExplanationAtSameIndex() async throws {
        let current = try session(["a", "b"])
        let ports = AnswerPorts(snapshot: .init(activeSession: current))
        let outcome = try await ports.answer.execute(expected: current, choice: .unknown)
        guard case .explanation(let next) = outcome else { return XCTFail("Expected explanation") }
        XCTAssertEqual(next.index, 0)
        XCTAssertEqual(next.phase, .explanation)
        XCTAssertEqual(next.responses, ["a": .unknown])
        let saved = try await ports.learning.load()
        XCTAssertEqual(saved.activeSession, next)
        XCTAssertTrue(saved.progress["a"]?.needsReview == true)
    }

    func testKnownOnFinalCardCompletesWithSummary() async throws {
        let current = try session(["a", "b"], index: 1, responses: ["a": .unknown])
        let ports = AnswerPorts(snapshot: .init(progress: ["a": .init(choice: .unknown, answeredAt: .distantPast)],
                                                activeSession: current))
        let outcome = try await ports.answer.execute(expected: current, choice: .known)
        guard case .completed(let summary) = outcome else { return XCTFail("Expected summary") }
        XCTAssertEqual(summary, try SessionSummary(completed: 2, known: 1, unknown: 1,
                                                   reviewCardIDs: ["a"]))
        let saved = try await ports.learning.load()
        XCTAssertNil(saved.activeSession)
        XCTAssertEqual(saved.lastSummary, summary)
        XCTAssertEqual(saved.progress["b"]?.choice, .known)
    }

    func testStaleOrRepeatedAnswerCannotOverwriteNextState() async throws {
        let current = try session(["a", "b"])
        let ports = AnswerPorts(snapshot: .init(activeSession: current))
        _ = try await ports.answer.execute(expected: current, choice: .known)
        do {
            _ = try await ports.answer.execute(expected: current, choice: .unknown)
            XCTFail("Expected stale response")
        } catch { XCTAssertEqual(error as? AnswerStudyCardError, .staleSession) }
        let saved = try await ports.learning.load()
        XCTAssertEqual(saved.progress["a"]?.choice, .known)
        XCTAssertEqual(saved.activeSession?.index, 1)
        let writeCount = await ports.learning.writeCount
        XCTAssertEqual(writeCount, 1)
    }

    func testWriteFailureDoesNotAdvanceOrChangeProgress() async throws {
        let current = try session(["a", "b"])
        let ports = AnswerPorts(snapshot: .init(activeSession: current), failWrite: true)
        do {
            _ = try await ports.answer.execute(expected: current, choice: .known)
            XCTFail("Expected save failure")
        } catch { XCTAssertTrue(error is TestWriteError) }
        let saved = try await ports.learning.load()
        XCTAssertEqual(saved.activeSession, current)
        XCTAssertTrue(saved.progress.isEmpty)
    }

    func testConcurrentButtonAndGestureOnlyCommitOnce() async throws {
        let current = try session(["a", "b"])
        let ports = AnswerPorts(snapshot: .init(activeSession: current), delayWrite: true)
        async let first = ports.answer.execute(expected: current, choice: .known)
        await ports.learning.waitForWriteStart()
        do {
            _ = try await ports.answer.execute(expected: current, choice: .unknown)
            XCTFail("Expected in-flight rejection")
        } catch { XCTAssertEqual(error as? AnswerStudyCardError, .busy) }
        await ports.learning.releaseWrite()
        _ = try await first
        let saved = try await ports.learning.load()
        XCTAssertEqual(saved.progress["a"]?.choice, .known)
        let writeCount = await ports.learning.writeCount
        XCTAssertEqual(writeCount, 1)
    }
}

private struct AnswerPorts {
    let now = Date(timeIntervalSince1970: 123)
    let learning: TestAnswerLearning
    let answer: AnswerStudyCard

    init(snapshot: LearningSnapshot, failWrite: Bool = false, delayWrite: Bool = false) {
        let learning = TestAnswerLearning(snapshot: snapshot, failWrite: failWrite, delayWrite: delayWrite)
        self.learning = learning
        answer = AnswerStudyCard(learning: learning, clock: TestClock(instant: now))
    }
}

private struct TestClock: Clock {
    let instant: Date
    func now() -> Date { instant }
}

private enum TestWriteError: Error { case failed }

private actor TestAnswerLearning: LearningRepository {
    private var snapshot: LearningSnapshot
    private let failWrite: Bool
    private let delayWrite: Bool
    private var writeStarted: CheckedContinuation<Void, Never>?
    private var release: CheckedContinuation<Void, Never>?
    private var hasStartedWrite = false
    private(set) var writeCount = 0

    init(snapshot: LearningSnapshot, failWrite: Bool, delayWrite: Bool) {
        self.snapshot = snapshot
        self.failWrite = failWrite
        self.delayWrite = delayWrite
    }

    func load() throws -> LearningSnapshot { snapshot }
    func replace(with snapshot: LearningSnapshot) async throws {
        if failWrite { throw TestWriteError.failed }
        if delayWrite {
            hasStartedWrite = true
            writeStarted?.resume()
            writeStarted = nil
            await withCheckedContinuation { release = $0 }
        }
        self.snapshot = snapshot
        writeCount += 1
    }
    func waitForWriteStart() async {
        if hasStartedWrite { return }
        await withCheckedContinuation { writeStarted = $0 }
    }
    func releaseWrite() { release?.resume(); release = nil }
}

private func session(_ ids: [CardID], index: Int = 0,
                     responses: [CardID: StudyChoice] = [:]) throws -> StudySession {
    try StudySession(id: UUID(), mode: .general, cardIDs: ids, index: index, responses: responses)
}
