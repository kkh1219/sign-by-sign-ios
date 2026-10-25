import Foundation
import XCTest
@testable import SignBySignCore

final class OfflineTextCandidatesTests: XCTestCase {
    func testOCRKeepsDistinctVisibleSignTextWithoutMeaningOrCategory() async {
        let recognizer = StubRecognizer(result: .success([
            RecognizedKoreanText(text: "  금연구역  ", confidence: 0.9),
            RecognizedKoreanText(text: "금연구역", confidence: 0.8),
            RecognizedKoreanText(text: "NO SMOKING", confidence: 0.95),
            RecognizedKoreanText(text: "화장실", confidence: 0.7)
        ]))
        let outcome = await LoadOfflineTextCandidates(recognizer: recognizer).execute(Data([1]))
        XCTAssertEqual(outcome, .candidates(["NO SMOKING", "금연구역", "화장실"]))
    }

    func testLatinTextAndUnsupportedLanguageHaveDifferentRecoveryStates() async {
        let noText = LoadOfflineTextCandidates(recognizer: StubRecognizer(result: .success([
            RecognizedKoreanText(text: "Cafe", confidence: 0.9)
        ])))
        let noTextOutcome = await noText.execute(Data([1]))
        XCTAssertEqual(noTextOutcome, .candidates(["Cafe"]))
        let unsupported = LoadOfflineTextCandidates(recognizer: StubRecognizer(
            result: .failure(KoreanTextRecognitionError.unsupportedLanguage)))
        let unsupportedOutcome = await unsupported.execute(Data([1]))
        XCTAssertEqual(unsupportedOutcome, .unavailable)
    }

    func testLowConfidenceMixedScriptNoiseIsNotOfferedAsSignText() async {
        let recognizer = StubRecognizer(result: .success([
            RecognizedKoreanText(text: "후후 토 10!", confidence: 0.3),
            RecognizedKoreanText(text: "HANJUNGSUN", confidence: 0.5),
            RecognizedKoreanText(text: "---", confidence: 0.95)
        ]))
        let outcome = await LoadOfflineTextCandidates(recognizer: recognizer).execute(Data([1]))
        XCTAssertEqual(outcome, .candidates(["HANJUNGSUN"]))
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
