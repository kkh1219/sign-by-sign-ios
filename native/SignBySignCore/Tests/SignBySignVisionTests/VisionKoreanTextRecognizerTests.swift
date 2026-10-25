import Foundation
import XCTest
import SignBySignCore
import SignBySignVision

final class VisionKoreanTextRecognizerTests: XCTestCase {
    func testEmptyImageIsRejectedWithoutRequestingVision() async {
        do { _ = try await VisionKoreanTextRecognizer().recognize(Data()); XCTFail("Expected invalid image") }
        catch { XCTAssertEqual(error as? KoreanTextRecognitionError, .invalidImage) }
    }

    func testRealSignPhotoEitherOffersTextOrReportsUnsupportedRuntime() async throws {
        let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let photo = try Data(contentsOf: source.appendingPathComponent("../../../../assets/signs/restroom.jpg").standardizedFileURL)
        let recognizer = VisionKoreanTextRecognizer()
        do {
            let outcome = await LoadOfflineTextCandidates(recognizer: recognizer).execute(photo)
            if case .candidates(let texts) = outcome {
                XCTAssertTrue(texts.allSatisfy { $0.rangeOfCharacter(from: .alphanumerics) != nil })
            } else {
                XCTAssertTrue(outcome == .noText || outcome == .unavailable,
                              "Vision must report no text or unsupported Korean explicitly")
            }
        }
    }

    func testRomanLettersOnHanjaStorefrontCanBeReadAsPrinted() async throws {
        let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let photo = try Data(contentsOf: source.appendingPathComponent("Fixtures/hanjungsun.jpg"))
        let recognized = try await VisionKoreanTextRecognizer().recognize(photo)
        XCTAssertTrue(recognized.contains { $0.text == "HANJUNGSUN" }, recognized.description)
    }
}
