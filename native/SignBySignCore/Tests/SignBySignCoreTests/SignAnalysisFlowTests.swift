import Foundation
import XCTest
@testable import SignBySignCore

final class SignAnalysisFlowTests: XCTestCase {
    func testPhotoBReplacesAAndLateAResultIsIgnored() async throws {
        let analyzer = DeferredAnalyzer()
        let flow = SignAnalysisFlow(analyzer: analyzer, idGenerator: SequentialIDs())
        let first = Task { try await flow.analyze(draftID: "A", image: Data([1]), languages: [.en, .ja]) }
        let requestA = await analyzer.waitForRequest(count: 1)
        let second = Task { try await flow.analyze(draftID: "B", image: Data([2]), languages: [.en, .ja]) }
        let requestB = await analyzer.waitForRequest(count: 2)
        await analyzer.complete(requestB.requestID, with: result(requestB.requestID, korean: "화장실"))
        let secondResult = try await second.value
        XCTAssertEqual(secondResult?.korean, "화장실")
        await analyzer.complete(requestA.requestID, with: result(requestA.requestID, korean: "금연구역"))
        let firstResult = try await first.value
        XCTAssertNil(firstResult)
    }

    func testCancelThenRetrySameDraftIgnoresOldAttempt() async throws {
        let analyzer = DeferredAnalyzer()
        let flow = SignAnalysisFlow(analyzer: analyzer, idGenerator: SequentialIDs())
        let first = Task { try await flow.analyze(draftID: "A", image: Data([1]), languages: [.en]) }
        let requestA = await analyzer.waitForRequest(count: 1)
        await flow.cancel(draftID: "A")
        let retry = Task { try await flow.analyze(draftID: "A", image: Data([1]), languages: [.en]) }
        let requestB = await analyzer.waitForRequest(count: 2)
        await analyzer.complete(requestA.requestID, with: result(requestA.requestID, korean: "오래된 결과"))
        let firstResult = try await first.value
        XCTAssertNil(firstResult)
        await analyzer.complete(requestB.requestID, with: result(requestB.requestID, korean: "새 결과"))
        let retryResult = try await retry.value
        XCTAssertEqual(retryResult?.korean, "새 결과")
    }

    func testMismatchedServerRequestIDIsRejected() async throws {
        let analyzer = DeferredAnalyzer()
        let flow = SignAnalysisFlow(analyzer: analyzer, idGenerator: SequentialIDs())
        let task = Task { try await flow.analyze(draftID: "A", image: Data([1]), languages: [.en]) }
        let request = await analyzer.waitForRequest(count: 1)
        await analyzer.complete(request.requestID, with: result(UUID(), korean: "화장실"))
        do { _ = try await task.value; XCTFail("Expected mismatched ID to fail") }
        catch { XCTAssertEqual(error as? SignAnalysisError, .invalidResponse) }
    }

    func testSelectedPhraseAndVisibleTextAreSentWithNewSuggestion() async throws {
        let analyzer = DeferredAnalyzer()
        let flow = SignAnalysisFlow(analyzer: analyzer, idGenerator: SequentialIDs())
        let task = Task { try await flow.analyze(draftID: "A", image: Data([1]),
                                                  languages: [.en, .ja], focusKorean: "화장실",
                                                  visibleTexts: ["화장실", "RESTROOM"]) }
        let request = await analyzer.waitForRequest(count: 1)
        XCTAssertEqual(request.focusKorean, "화장실")
        XCTAssertEqual(request.visibleTexts, ["화장실", "RESTROOM"])
        await analyzer.complete(request.requestID, with: result(request.requestID, korean: "화장실"))
        _ = try await task.value
    }

    private func result(_ requestID: UUID, korean: String) -> SignAnalysisResult {
        SignAnalysisResult(requestID: requestID, found: true, korean: korean, category: .restrooms,
                           alternatives: [], uncertain: false, uncertaintyReason: "",
                           localized: [.en: SignAnalysisMeaning(meaning: "Restroom", context: "Use this restroom."),
                                       .ja: SignAnalysisMeaning(meaning: "トイレ", context: "こちらのトイレを利用できます。")])
    }
}

private final class SequentialIDs: IDGenerator, @unchecked Sendable {
    private let lock = NSLock()
    private var counter: UInt64 = 0
    func newID() -> UUID {
        lock.lock(); defer { lock.unlock() }
        counter += 1
        return UUID(uuidString: String(format: "00000000-0000-4000-8000-%012llx", counter))!
    }
}

private actor DeferredAnalyzer: SignAnalyzer {
    private var requests: [SignAnalysisRequest] = []
    private var pending: [UUID: CheckedContinuation<SignAnalysisResult, Error>] = [:]

    func analyze(_ request: SignAnalysisRequest) async throws -> SignAnalysisResult {
        requests.append(request)
        return try await withCheckedThrowingContinuation { pending[request.requestID] = $0 }
    }

    func waitForRequest(count: Int) async -> SignAnalysisRequest {
        while requests.count < count { await Task.yield() }
        return requests[count - 1]
    }

    func complete(_ id: UUID, with result: SignAnalysisResult) {
        pending.removeValue(forKey: id)?.resume(returning: result)
    }
}
