import Foundation

public typealias CardID = String

public enum AppLanguage: String, Codable, CaseIterable, Sendable { case en, ja }
public enum StudyChoice: String, Codable, Sendable { case known, unknown }
public enum SessionMode: String, Codable, Sendable { case general, review, personal }
public enum SessionPhase: String, Codable, Sendable { case card, explanation }
public enum MeaningStatus: String, Codable, Sendable { case curated, userConfirmed, aiDraft, missing }
public enum CardSource: String, Codable, Sendable { case bundled, personal }

public enum TravelFocus: String, Codable, CaseIterable, Sendable {
    case mustKnow = "must_know"
    case exploreMore = "explore_more"
    case allSigns = "all"
}

public enum SignCategory: String, Codable, CaseIterable, Sendable {
    case transport
    case restrooms = "restroom"
    case safety
    case medical
    case amenities
    case restaurants = "restaurant"
    case cafes = "cafe"
    case shopping
    case sights
    case stay

    public var group: TravelFocus {
        switch self {
        case .transport, .restrooms, .safety, .medical: .mustKnow
        case .amenities, .restaurants, .cafes, .shopping, .sights, .stay: .exploreMore
        }
    }

    public init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer().decode(String.self)
        guard let category = Self(rawValue: value == "health" ? "medical" : value) else {
            throw DecodingError.dataCorruptedError(in: try decoder.singleValueContainer(),
                                                   debugDescription: "Unknown sign category")
        }
        self = category
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

public enum PhotoReference: Codable, Equatable, Sendable {
    case bundled(String)
    case personal(String)
}

public enum AudioReference: Codable, Equatable, Sendable {
    case bundled(String)
    case synthesizedKorean
}

public struct PhotoFocus: Codable, Equatable, Sendable {
    public let scale: Double
    public let x: Double
    public let y: Double

    public init(scale: Double, x: Double, y: Double) {
        self.scale = scale
        self.x = x
        self.y = y
    }
}

public struct LocalizedMeaning: Codable, Equatable, Sendable {
    public let meaning: String
    public let context: String
    public let status: MeaningStatus

    public init(meaning: String, context: String, status: MeaningStatus) {
        self.meaning = meaning
        self.context = context
        self.status = status
    }
}

public struct SignCard: Codable, Equatable, Identifiable, Sendable {
    public let id: CardID
    public let korean: String
    public let category: SignCategory
    public let photo: PhotoReference
    public let photoFocus: PhotoFocus?
    public let audio: AudioReference
    public var meanings: [AppLanguage: LocalizedMeaning]
    public var places: [AppLanguage: String]?
    public var notes: [AppLanguage: String]?
    public let createdAt: Date?
    public let source: CardSource
    public let ordinal: Int?

    public init(
        id: CardID, korean: String, category: SignCategory, photo: PhotoReference,
        audio: AudioReference, meanings: [AppLanguage: LocalizedMeaning],
        source: CardSource, ordinal: Int?, places: [AppLanguage: String]? = nil,
        notes: [AppLanguage: String]? = nil, createdAt: Date? = nil,
        photoFocus: PhotoFocus? = nil
    ) {
        self.id = id
        self.korean = korean
        self.category = category
        self.photo = photo
        self.photoFocus = photoFocus
        self.audio = audio
        self.meanings = meanings
        self.places = places
        self.notes = notes
        self.createdAt = createdAt
        self.source = source
        self.ordinal = ordinal
    }

    public func meaning(for language: AppLanguage) -> LocalizedMeaning? {
        meanings[language]
    }

    public func place(for language: AppLanguage) -> String? {
        places?[language]
    }
}

public struct LearningProgress: Codable, Equatable, Sendable {
    public let choice: StudyChoice
    public let answeredAt: Date

    public var needsReview: Bool { choice == .unknown }

    public init(choice: StudyChoice, answeredAt: Date) {
        self.choice = choice
        self.answeredAt = answeredAt
    }
}

public enum AppScreen: String, Codable, CaseIterable, Sendable {
    case onboarding = "S00"
    case home = "S01"
    case countPicker = "S01a"
    case card = "S02"
    case explanation = "S03"
    case summary = "S04"
    case review = "S05"
    case settings = "S06"
    case zoom = "S08"
    case capture = "S09"
    case analysis = "S10"
    case mySigns = "S11"
}

public enum AppOverlay: String, Codable, CaseIterable, Sendable {
    case changeChoice = "M01"
    case replaceSession = "M02"
    case deletePersonalCard = "M03"
    case resetProgress = "M04"
    case privacy = "M05"
}
