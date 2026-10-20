import Foundation

public struct LearningSnapshot: Codable, Equatable, Sendable {
    public var personalCards: [SignCard]
    public var progress: [CardID: LearningProgress]
    public var activeSession: StudySession?
    public var lastSummary: SessionSummary?

    public init(
        personalCards: [SignCard] = [], progress: [CardID: LearningProgress] = [:],
        activeSession: StudySession? = nil, lastSummary: SessionSummary? = nil
    ) {
        self.personalCards = personalCards
        self.progress = progress
        self.activeSession = activeSession
        self.lastSummary = lastSummary
    }
}

public enum Appearance: String, Codable, Sendable { case light, dark }

public struct AppPreferences: Codable, Equatable, Sendable {
    public var language: AppLanguage
    public var appearance: Appearance
    public var autoPlay: Bool
    public var completedOnboarding: Bool
    public var selectedFocus: TravelFocus
    public var selectedCategory: SignCategory?

    public init(
        language: AppLanguage = .en, appearance: Appearance = .light,
        autoPlay: Bool = false, completedOnboarding: Bool = false,
        selectedFocus: TravelFocus = .mustKnow, selectedCategory: SignCategory? = nil
    ) {
        self.language = language
        self.appearance = appearance
        self.autoPlay = autoPlay
        self.completedOnboarding = completedOnboarding
        self.selectedFocus = selectedFocus
        self.selectedCategory = selectedCategory
    }
}

public protocol CatalogRepository: Sendable {
    func loadBundledCards() async throws -> [SignCard]
}

public protocol LearningRepository: Sendable {
    func load() async throws -> LearningSnapshot
    func replace(with snapshot: LearningSnapshot) async throws
}

public protocol PreferencesRepository: Sendable {
    func load() async throws -> AppPreferences
    func replace(with preferences: AppPreferences) async throws
}

public protocol Clock: Sendable {
    func now() -> Date
}

public protocol IDGenerator: Sendable {
    func newID() -> UUID
}

public protocol PronunciationPlaying: AnyObject {
    func play(_ card: SignCard) throws
}
