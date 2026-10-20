public struct HomeOverview: Sendable {
    public let selectedFocus: TravelFocus
    public let selectedCategory: SignCategory?
    public let totalCount: Int
    public let seenCount: Int
    public let reviewCount: Int
    public let activeSession: StudySession?
    private let focusCounts: [TravelFocus: Int]
    private let categoryCounts: [SignCategory: Int]

    public init(cards: [SignCard], snapshot: LearningSnapshot, preferences: AppPreferences) {
        let allCards = cards + snapshot.personalCards
        let cardIDs = Set(allCards.map(\.id))
        let answeredIDs = cardIDs.intersection(snapshot.progress.keys)

        selectedFocus = preferences.selectedFocus
        if let category = preferences.selectedCategory,
           preferences.selectedFocus == .allSigns || category.group == preferences.selectedFocus {
            selectedCategory = category
        } else {
            selectedCategory = nil
        }
        totalCount = allCards.count
        seenCount = answeredIDs.count
        reviewCount = answeredIDs.filter { snapshot.progress[$0]?.needsReview == true }.count
        activeSession = snapshot.activeSession

        focusCounts = [
            .mustKnow: allCards.filter { $0.category.group == .mustKnow }.count,
            .exploreMore: allCards.filter { $0.category.group == .exploreMore }.count,
            .allSigns: allCards.count
        ]
        categoryCounts = Dictionary(grouping: allCards, by: \.category).mapValues(\.count)
    }

    public func count(for focus: TravelFocus) -> Int { focusCounts[focus] ?? 0 }
    public func categoryCount(_ category: SignCategory) -> Int { categoryCounts[category] ?? 0 }

    public var selectedCount: Int {
        if let selectedCategory { return categoryCount(selectedCategory) }
        return count(for: selectedFocus)
    }

    public var visibleCategories: [SignCategory] {
        SignCategory.allCases.filter { selectedFocus == .allSigns || $0.group == selectedFocus }
    }
}

public struct LoadHomeOverview: Sendable {
    private let catalog: any CatalogRepository
    private let learning: any LearningRepository
    private let preferences: any PreferencesRepository

    public init(catalog: any CatalogRepository, learning: any LearningRepository,
                preferences: any PreferencesRepository) {
        self.catalog = catalog
        self.learning = learning
        self.preferences = preferences
    }

    public func execute() async throws -> HomeOverview {
        async let cards = catalog.loadBundledCards()
        async let snapshot = learning.load()
        async let settings = preferences.load()
        return try await HomeOverview(cards: cards, snapshot: snapshot, preferences: settings)
    }
}

public enum HomeSelectionError: Error, Equatable, Sendable {
    case categoryOutsideFocus
}

public struct SelectHomeScope: Sendable {
    private let preferences: any PreferencesRepository

    public init(preferences: any PreferencesRepository) { self.preferences = preferences }

    public func selectFocus(_ focus: TravelFocus) async throws {
        var settings = try await preferences.load()
        guard settings.selectedFocus != focus else { return }
        settings.selectedFocus = focus
        settings.selectedCategory = nil
        try await preferences.replace(with: settings)
    }

    public func selectCategory(_ category: SignCategory?) async throws {
        var settings = try await preferences.load()
        guard category == nil || settings.selectedFocus == .allSigns ||
              category?.group == settings.selectedFocus else {
            throw HomeSelectionError.categoryOutsideFocus
        }
        guard settings.selectedCategory != category else { return }
        settings.selectedCategory = category
        try await preferences.replace(with: settings)
    }
}
