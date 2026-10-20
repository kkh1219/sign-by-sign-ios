import Foundation

public enum SessionValidationError: Error, Equatable, Sendable {
    case emptyCards
    case emptyCardID
    case duplicateCardID
    case invalidIndex
    case incompletePriorResponses
    case responseOutsideCompletedCards
    case currentCardNotAnswered
    case autoplayOutsideAnsweredCards
    case invalidSummary
}

public struct StudySession: Codable, Equatable, Sendable {
    public let id: UUID
    public let mode: SessionMode
    public let selectedGroup: TravelFocus?
    public let selectedCategory: SignCategory?
    public let cardIDs: [CardID]
    public private(set) var index: Int
    public private(set) var phase: SessionPhase
    public private(set) var responses: [CardID: StudyChoice]
    public private(set) var autoPlayedIDs: Set<CardID>

    public var currentCardID: CardID { cardIDs[index] }

    public init(
        id: UUID, mode: SessionMode, selectedGroup: TravelFocus? = nil,
        selectedCategory: SignCategory? = nil, cardIDs: [CardID], index: Int = 0,
        phase: SessionPhase = .card, responses: [CardID: StudyChoice] = [:],
        autoPlayedIDs: Set<CardID> = []
    ) throws {
        self.id = id
        self.mode = mode
        self.selectedGroup = selectedGroup
        self.selectedCategory = selectedCategory
        self.cardIDs = cardIDs
        self.index = index
        self.phase = phase
        self.responses = responses
        self.autoPlayedIDs = autoPlayedIDs
        try validate()
    }

    public func validate() throws {
        guard !cardIDs.isEmpty else { throw SessionValidationError.emptyCards }
        guard cardIDs.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            throw SessionValidationError.emptyCardID
        }
        guard Set(cardIDs).count == cardIDs.count else { throw SessionValidationError.duplicateCardID }
        guard cardIDs.indices.contains(index) else { throw SessionValidationError.invalidIndex }
        let prior = Set(cardIDs.prefix(index))
        guard prior.isSubset(of: Set(responses.keys)) else {
            throw SessionValidationError.incompletePriorResponses
        }
        let allowed = phase == .explanation ? Set(cardIDs.prefix(index + 1)) : prior
        guard Set(responses.keys).isSubset(of: allowed) else {
            throw SessionValidationError.responseOutsideCompletedCards
        }
        if phase == .explanation && responses[currentCardID] == nil {
            throw SessionValidationError.currentCardNotAnswered
        }
        guard autoPlayedIDs.isSubset(of: Set(responses.keys)) else {
            throw SessionValidationError.autoplayOutsideAnsweredCards
        }
    }

    public func replacingState(
        index: Int, phase: SessionPhase, responses: [CardID: StudyChoice],
        autoPlayedIDs: Set<CardID>
    ) throws -> StudySession {
        try StudySession(
            id: id, mode: mode, selectedGroup: selectedGroup, selectedCategory: selectedCategory,
            cardIDs: cardIDs, index: index, phase: phase, responses: responses,
            autoPlayedIDs: autoPlayedIDs
        )
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        do {
            try self.init(
                id: values.decode(UUID.self, forKey: .id),
                mode: values.decode(SessionMode.self, forKey: .mode),
                selectedGroup: values.decodeIfPresent(TravelFocus.self, forKey: .selectedGroup),
                selectedCategory: values.decodeIfPresent(SignCategory.self, forKey: .selectedCategory),
                cardIDs: values.decode([CardID].self, forKey: .cardIDs),
                index: values.decode(Int.self, forKey: .index),
                phase: values.decode(SessionPhase.self, forKey: .phase),
                responses: values.decode([CardID: StudyChoice].self, forKey: .responses),
                autoPlayedIDs: values.decode(Set<CardID>.self, forKey: .autoPlayedIDs)
            )
        } catch let error as SessionValidationError {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid study session: \(error)"))
        }
    }

    private enum CodingKeys: String, CodingKey {
        case id, mode, selectedGroup, selectedCategory, cardIDs, index, phase, responses, autoPlayedIDs
    }
}

public struct SessionSummary: Codable, Equatable, Sendable {
    public let completed: Int
    public let known: Int
    public let unknown: Int
    public let reviewCardIDs: [CardID]

    public init(completed: Int, known: Int, unknown: Int, reviewCardIDs: [CardID] = []) throws {
        guard completed >= 0, known >= 0, unknown >= 0, known + unknown == completed,
              reviewCardIDs.count <= min(unknown, 5), Set(reviewCardIDs).count == reviewCardIDs.count,
              reviewCardIDs.allSatisfy({ !$0.isEmpty }) else {
            throw SessionValidationError.invalidSummary
        }
        self.completed = completed
        self.known = known
        self.unknown = unknown
        self.reviewCardIDs = reviewCardIDs
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        do {
            try self.init(
                completed: values.decode(Int.self, forKey: .completed),
                known: values.decode(Int.self, forKey: .known),
                unknown: values.decode(Int.self, forKey: .unknown),
                reviewCardIDs: values.decodeIfPresent([CardID].self, forKey: .reviewCardIDs) ?? []
            )
        } catch let error as SessionValidationError {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid summary: \(error)"))
        }
    }

    private enum CodingKeys: String, CodingKey { case completed, known, unknown, reviewCardIDs }
}
