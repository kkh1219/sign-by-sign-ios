import Foundation

public struct CompletionOverview: Sendable {
    public let summary: SessionSummary
    public let previewCards: [SignCard]
}

public struct LoadCompletionOverview: Sendable {
    private let catalog: any CatalogRepository
    private let learning: any LearningRepository

    public init(catalog: any CatalogRepository, learning: any LearningRepository) {
        self.catalog = catalog
        self.learning = learning
    }

    public func execute() async throws -> CompletionOverview? {
        async let bundled = catalog.loadBundledCards()
        let snapshot = try await learning.load()
        guard let summary = snapshot.lastSummary else { return nil }
        let loadedBundled = try await bundled
        let cards = uniqueCards(loadedBundled + snapshot.personalCards)
        let byID = Dictionary(uniqueKeysWithValues: cards.map { ($0.id, $0) })
        return CompletionOverview(summary: summary,
                                  previewCards: summary.reviewCardIDs.compactMap { byID[$0] })
    }
}

public struct ReviewItem: Sendable {
    public let card: SignCard
    public let meaning: LocalizedMeaning?
    public let place: String?
}

public struct ReviewOverview: Sendable {
    public let items: [ReviewItem]
    public let language: AppLanguage
}

public struct LoadReviewOverview: Sendable {
    private let catalog: any CatalogRepository
    private let learning: any LearningRepository
    private let preferences: any PreferencesRepository

    public init(catalog: any CatalogRepository, learning: any LearningRepository,
                preferences: any PreferencesRepository) {
        self.catalog = catalog
        self.learning = learning
        self.preferences = preferences
    }

    public func execute() async throws -> ReviewOverview {
        async let bundled = catalog.loadBundledCards()
        async let saved = learning.load()
        async let settings = preferences.load()
        let snapshot = try await saved
        let preferencesValue = try await settings
        let language = preferencesValue.language
        let loadedBundled = try await bundled
        let cards = uniqueCards(loadedBundled + snapshot.personalCards)
        let sorted = cards.filter { snapshot.progress[$0.id]?.needsReview == true }
            .sorted { left, right in
                let leftDate = snapshot.progress[left.id]?.answeredAt ?? .distantFuture
                let rightDate = snapshot.progress[right.id]?.answeredAt ?? .distantFuture
                return leftDate == rightDate ? left.id < right.id : leftDate < rightDate
            }
        return ReviewOverview(items: sorted.map { card in
            ReviewItem(card: card, meaning: card.meaning(for: language),
                       place: card.place(for: language))
        }, language: language)
    }
}

private func uniqueCards(_ cards: [SignCard]) -> [SignCard] {
    var seen = Set<CardID>()
    return cards.filter { seen.insert($0.id).inserted }
}
