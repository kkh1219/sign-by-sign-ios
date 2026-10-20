import Foundation
import XCTest
@testable import SignBySignCore

final class OfflineTextCandidatesTests: XCTestCase {
    func testOCRKeepsOnlyDistinctKoreanCandidatesWithoutMeaningOrCategory() async {
        let recognizer = StubRecognizer(result: .success([
            RecognizedKoreanText(text: "  금연구역  ", confidence: 0.9),
            RecognizedKoreanText(text: "금연구역", confidence: 0.8),
            RecognizedKoreanText(text: "NO SMOKING", confidence: 0.95),
            RecognizedKoreanText(text: "화장실", confidence: 0.7)
        ]))
        let outcome = await LoadOfflineTextCandidates(recognizer: recognizer).execute(Data([1]))
        XCTAssertEqual(outcome, .candidates(["금연구역", "화장실"]))
    }

    func testNoKoreanAndUnsupportedLanguageHaveDifferentRecoveryStates() async {
        let noText = LoadOfflineTextCandidates(recognizer: StubRecognizer(result: .success([
            RecognizedKoreanText(text: "Cafe", confidence: 0.9)
        ])))
        let noTextOutcome = await noText.execute(Data([1]))
        XCTAssertEqual(noTextOutcome, .noText)
        let unsupported = LoadOfflineTextCandidates(recognizer: StubRecognizer(
            result: .failure(KoreanTextRecognitionError.unsupportedLanguage)))
        let unsupportedOutcome = await unsupported.execute(Data([1]))
        XCTAssertEqual(unsupportedOutcome, .unavailable)
    }

    func testRecognitionFailureCanRecoverWithDirectEntry() async {
        let useCase = LoadOfflineTextCandidates(recognizer: StubRecognizer(
            result: .failure(KoreanTextRecognitionError.recognitionFailed)))
        let outcome = await useCase.execute(Data([1]))
        XCTAssertEqual(outcome, .failed)
    }

    func testSelectingOCRTextDoesNotInventMeaningOrCategory() {
        let draft = OfflineSignDraft.fromOCR("금연구역")
        XCTAssertEqual(draft.korean, "금연구역")
        XCTAssertTrue(draft.meaning.isEmpty)
        XCTAssertNil(draft.category)
    }
}

private struct StubRecognizer: KoreanTextRecognizer {
    let result: Result<[RecognizedKoreanText], KoreanTextRecognitionError>
    func recognize(_ image: Data) async throws -> [RecognizedKoreanText] { try result.get() }
}
