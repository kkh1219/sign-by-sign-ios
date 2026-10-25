import Foundation

public struct RecognizedKoreanText: Equatable, Sendable {
    public let text: String
    public let confidence: Float

    public init(text: String, confidence: Float) {
        self.text = text
        self.confidence = confidence
    }
}

public enum KoreanTextRecognitionError: Error, Equatable, Sendable {
    case unsupportedLanguage, invalidImage, recognitionFailed
}

public protocol KoreanTextRecognizer: Sendable {
    func recognize(_ image: Data) async throws -> [RecognizedKoreanText]
}

/// OCR produces visible text candidates only. It cannot establish meaning or a tourist category.
public enum OfflineTextCandidates: Equatable, Sendable {
    case candidates([String]), noText, unavailable, failed
}

public struct OfflineSignDraft: Equatable, Sendable {
    public var korean: String
    public var meaning: String
    public var category: SignCategory?
    public var place: String
    public var note: String

    public init(korean: String = "", meaning: String = "", category: SignCategory? = nil,
                place: String = "", note: String = "") {
        self.korean = korean
        self.meaning = meaning
        self.category = category
        self.place = place
        self.note = note
    }

    public static func fromOCR(_ text: String) -> OfflineSignDraft {
        OfflineSignDraft(korean: text)
    }
}

public struct LoadOfflineTextCandidates: Sendable {
    private let recognizer: any KoreanTextRecognizer

    public init(recognizer: any KoreanTextRecognizer) { self.recognizer = recognizer }

    public func execute(_ image: Data) async -> OfflineTextCandidates {
        guard !image.isEmpty else { return .failed }
        do {
            let recognized = try await recognizer.recognize(image)
            var seen = Set<String>()
            let candidates = recognized
                .sorted { $0.confidence > $1.confidence }
                .compactMap { item -> String? in
                    let text = item.text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard item.confidence >= 0.4, text.count <= 80,
                          text.rangeOfCharacter(from: .alphanumerics) != nil,
                          seen.insert(text).inserted else { return nil }
                    return text
                }
            let top = Array(candidates.prefix(5))
            return top.isEmpty ? .noText : .candidates(top)
        } catch KoreanTextRecognitionError.unsupportedLanguage {
            return .unavailable
        } catch {
            return .failed
        }
    }
}
