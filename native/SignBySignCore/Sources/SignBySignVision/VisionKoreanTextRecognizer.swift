import Foundation
import SignBySignCore
import Vision

public struct VisionKoreanTextRecognizer: KoreanTextRecognizer {
    public init() {}

    public func recognize(_ image: Data) async throws -> [RecognizedKoreanText] {
        guard !image.isEmpty else { throw KoreanTextRecognitionError.invalidImage }
        return try await Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            let supported: [String]
            do { supported = try request.supportedRecognitionLanguages() }
            catch { throw KoreanTextRecognitionError.recognitionFailed }
            let languages = ["ko-KR", "en-US", "zh-Hant", "zh-Hans"]
                .filter { supported.contains($0) }
            guard !languages.isEmpty else {
                throw KoreanTextRecognitionError.unsupportedLanguage
            }
            request.recognitionLanguages = languages
            request.usesLanguageCorrection = false
            do { try VNImageRequestHandler(data: image, options: [:]).perform([request]) }
            catch { throw KoreanTextRecognitionError.recognitionFailed }
            try Task.checkCancellation()
            return (request.results ?? []).compactMap { observation -> RecognizedKoreanText? in
                guard let candidate = observation.topCandidates(1).first else { return nil }
                return RecognizedKoreanText(text: candidate.string, confidence: candidate.confidence)
            }
        }.value
    }
}
