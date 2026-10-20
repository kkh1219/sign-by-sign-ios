import Foundation

public enum CardSwipeDecision: Equatable, Sendable {
    case review
    case known
}

public struct CardSwipePolicy: Sendable {
    public let minimumCommitDistance: Double
    public let minimumPreviewDistance: Double
    public let horizontalDominance: Double

    public init(minimumCommitDistance: Double = 82, minimumPreviewDistance: Double = 25,
                horizontalDominance: Double = 1.1) {
        self.minimumCommitDistance = minimumCommitDistance
        self.minimumPreviewDistance = minimumPreviewDistance
        self.horizontalDominance = horizontalDominance
    }

    public func preview(horizontal: Double, vertical: Double) -> CardSwipeDecision? {
        classify(horizontal: horizontal, vertical: vertical, threshold: minimumPreviewDistance)
    }

    public func decision(horizontal: Double, vertical: Double) -> CardSwipeDecision? {
        classify(horizontal: horizontal, vertical: vertical, threshold: minimumCommitDistance)
    }

    private func classify(horizontal: Double, vertical: Double, threshold: Double) -> CardSwipeDecision? {
        guard horizontal.isFinite, vertical.isFinite,
              abs(horizontal) >= threshold,
              abs(horizontal) > abs(vertical) * horizontalDominance else { return nil }
        return horizontal < 0 ? .review : .known
    }
}

public enum StudyDeckError: Error, Equatable, Sendable {
    case missingCard(CardID)
}

public struct StudyDeck: Sendable {
    public let current: SignCard
    public let next: [SignCard]
    public let position: Int
    public let total: Int
    public let language: AppLanguage

    public init(current: SignCard, next: [SignCard], position: Int, total: Int, language: AppLanguage) {
        self.current = current
        self.next = next
        self.position = position
        self.total = total
        self.language = language
    }
}

public struct LoadStudyDeck: Sendable {
    private let catalog: any CatalogRepository
    private let learning: any LearningRepository
    private let preferences: any PreferencesRepository

    public init(catalog: any CatalogRepository, learning: any LearningRepository,
                preferences: any PreferencesRepository) {
        self.catalog = catalog
        self.learning = learning
        self.preferences = preferences
    }

    public func execute(session: StudySession) async throws -> StudyDeck {
        async let bundled = catalog.loadBundledCards()
        async let snapshot = learning.load()
        async let settings = preferences.load()
        let loadedBundled = try await bundled
        let loadedSnapshot = try await snapshot
        let loadedSettings = try await settings
        let all = loadedBundled + loadedSnapshot.personalCards
        let byID = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { bundled, _ in bundled })
        let visibleIDs = Array(session.cardIDs.dropFirst(session.index).prefix(3))
        let visible = try visibleIDs.map { id -> SignCard in
            guard let card = byID[id] else { throw StudyDeckError.missingCard(id) }
            return card
        }
        return StudyDeck(current: visible[0], next: Array(visible.dropFirst()),
                         position: session.index + 1, total: session.cardIDs.count,
                         language: loadedSettings.language)
    }
}
