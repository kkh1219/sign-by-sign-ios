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
public enum ThemePalette: String, Codable, CaseIterable, Sendable { case pink, mint, lemon, sky }

public struct AppPreferences: Codable, Equatable, Sendable {
    public var language: AppLanguage
    public var appearance: Appearance
    public var palette: ThemePalette
    public var autoPlay: Bool
    public var completedOnboarding: Bool
    public var selectedFocus: TravelFocus
    public var selectedCategory: SignCategory?

    public init(
        language: AppLanguage = .en, appearance: Appearance = .light, palette: ThemePalette = .pink,
        autoPlay: Bool = false, completedOnboarding: Bool = false,
        selectedFocus: TravelFocus = .mustKnow, selectedCategory: SignCategory? = nil
    ) {
        self.language = language
        self.appearance = appearance
        self.palette = palette
        self.autoPlay = autoPlay
        self.completedOnboarding = completedOnboarding
        self.selectedFocus = selectedFocus
        self.selectedCategory = selectedCategory
    }

    private enum CodingKeys: String, CodingKey {
        case language, appearance, palette, autoPlay, completedOnboarding, selectedFocus, selectedCategory
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        language = try container.decode(AppLanguage.self, forKey: .language)
        appearance = try container.decode(Appearance.self, forKey: .appearance)
        palette = try container.decodeIfPresent(ThemePalette.self, forKey: .palette) ?? .pink
        autoPlay = try container.decode(Bool.self, forKey: .autoPlay)
        completedOnboarding = try container.decode(Bool.self, forKey: .completedOnboarding)
        selectedFocus = try container.decode(TravelFocus.self, forKey: .selectedFocus)
        selectedCategory = try container.decodeIfPresent(SignCategory.self, forKey: .selectedCategory)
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
