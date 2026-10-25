import Foundation

public enum SignAnalysisError: Error, Equatable, Sendable {
    case unavailable, offline, timedOut, rateLimited, rejected, invalidResponse, serverFailure
}

public struct SignAnalysisRequest: Sendable {
    public let requestID: UUID
    public let image: Data
    public let languages: [AppLanguage]
    public let focusKorean: String?
    public let visibleTexts: [String]

    public init(requestID: UUID, image: Data, languages: [AppLanguage],
                focusKorean: String? = nil, visibleTexts: [String] = []) {
        self.requestID = requestID
        self.image = image
        self.languages = languages
        self.focusKorean = focusKorean
        self.visibleTexts = visibleTexts
    }
}

public struct SignAnalysisMeaning: Equatable, Sendable {
    public let meaning: String
    public let context: String
    public let placeType: String
    public let evidence: String
    public init(meaning: String, context: String, placeType: String = "", evidence: String = "") {
        self.meaning = meaning
        self.context = context
        self.placeType = placeType
        self.evidence = evidence
    }
}

public struct SignAnalysisResult: Equatable, Sendable {
    public let requestID: UUID
    public let found: Bool
    public let korean: String
    public let businessName: String
    public let category: SignCategory?
    public let alternatives: [String]
    public let uncertain: Bool
    public let uncertaintyReason: String
    public let localized: [AppLanguage: SignAnalysisMeaning]

    public init(requestID: UUID, found: Bool, korean: String, category: SignCategory?,
                alternatives: [String], uncertain: Bool, uncertaintyReason: String,
                localized: [AppLanguage: SignAnalysisMeaning], businessName: String = "") {
        self.requestID = requestID
        self.found = found
        self.korean = korean
        self.businessName = businessName
        self.category = category
        self.alternatives = alternatives
        self.uncertain = uncertain
        self.uncertaintyReason = uncertaintyReason
        self.localized = localized
    }
}

public protocol SignAnalyzer: Sendable {
    func analyze(_ request: SignAnalysisRequest) async throws -> SignAnalysisResult
}

public actor SignAnalysisFlow {
    private let analyzer: any SignAnalyzer
    private let idGenerator: any IDGenerator
    private var generation: UInt64 = 0
    private var active: (draftID: String, generation: UInt64, task: Task<SignAnalysisResult, Error>)?

    public init(analyzer: any SignAnalyzer, idGenerator: any IDGenerator) {
        self.analyzer = analyzer
        self.idGenerator = idGenerator
    }

    /// A superseded attempt returns nil even if its transport ignores cancellation.
    public func analyze(draftID: String, image: Data,
                        languages: [AppLanguage], focusKorean: String? = nil,
                        visibleTexts: [String] = []) async throws -> SignAnalysisResult? {
        active?.task.cancel()
        generation &+= 1
        let currentGeneration = generation
        let request = SignAnalysisRequest(requestID: idGenerator.newID(), image: image,
                                          languages: languages, focusKorean: focusKorean,
                                          visibleTexts: visibleTexts)
        let analyzer = self.analyzer
        let task = Task { try await analyzer.analyze(request) }
        active = (draftID, currentGeneration, task)
        do {
            let result = try await task.value
            guard active?.generation == currentGeneration else { return nil }
            guard result.requestID == request.requestID else { throw SignAnalysisError.invalidResponse }
            active = nil
            return result
        } catch {
            guard active?.generation == currentGeneration else { return nil }
            active = nil
            throw error
        }
    }

    public func cancel(draftID: String) {
        guard active?.draftID == draftID else { return }
        active?.task.cancel()
        active = nil
    }
}
