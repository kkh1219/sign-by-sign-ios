import Foundation

public struct SessionCountOptions: Equatable, Sendable {
    public let total: Int
    public let choices: [Int]
    public var defaultCount: Int? { choices.first }

    public init(total: Int) {
        self.total = max(0, total)
        choices = total > 0 ? Array(stride(from: 10, to: total, by: 10)) + [total] : []
    }
}

public struct PreparedStudySession: Equatable, Sendable {
    public let mode: SessionMode
    public let focus: TravelFocus?
    public let category: SignCategory?
    public let cardIDs: [CardID]
    public var countOptions: SessionCountOptions { SessionCountOptions(total: cardIDs.count) }

    public init(mode: SessionMode, focus: TravelFocus?, category: SignCategory?, cardIDs: [CardID]) {
        self.mode = mode
        self.focus = focus
        self.category = category
        self.cardIDs = cardIDs
    }
}

public enum SessionSetupError: Error, Equatable, Sendable {
    case invalidCount
    case selectionUnavailable
}

public enum StartSessionResult: Equatable, Sendable {
    case requiresConfirmation
    case started(StudySession)
}

public struct PrepareStudySession: Sendable {
    private let catalog: any CatalogRepository
    private let learning: any LearningRepository
    private let preferences: any PreferencesRepository

    public init(catalog: any CatalogRepository, learning: any LearningRepository,
                preferences: any PreferencesRepository) {
        self.catalog = catalog
        self.learning = learning
        self.preferences = preferences
    }

    public func execute(mode: SessionMode) async throws -> PreparedStudySession {
        async let cards = catalog.loadBundledCards()
        async let snapshot = learning.load()
        async let settings = preferences.load()
        let loadedCards = try await cards
        let loadedSnapshot = try await snapshot
        let loadedSettings = try await settings
        let focus = mode == .general ? loadedSettings.selectedFocus : nil
        let category: SignCategory?
        if mode == .general, let chosen = loadedSettings.selectedCategory,
           focus == .allSigns || chosen.group == focus {
            category = chosen
        } else {
            category = nil
        }
        return PreparedStudySession(
            mode: mode, focus: focus, category: category,
            cardIDs: SessionCardOrdering.orderedIDs(
                mode: mode, focus: focus, category: category,
                bundled: loadedCards, snapshot: loadedSnapshot
            )
        )
    }
}

public struct StartStudySession: Sendable {
    private let catalog: any CatalogRepository
    private let learning: any LearningRepository
    private let idGenerator: any IDGenerator

    public init(catalog: any CatalogRepository, learning: any LearningRepository,
                idGenerator: any IDGenerator) {
        self.catalog = catalog
        self.learning = learning
        self.idGenerator = idGenerator
    }

    public func execute(setup: PreparedStudySession, count: Int,
                        replaceExisting: Bool = false) async throws -> StartSessionResult {
        guard setup.countOptions.choices.contains(count) else { throw SessionSetupError.invalidCount }
        async let cards = catalog.loadBundledCards()
        var snapshot = try await learning.load()
        let currentIDs = SessionCardOrdering.orderedIDs(
            mode: setup.mode, focus: setup.focus, category: setup.category,
            bundled: try await cards, snapshot: snapshot
        )
        guard currentIDs.count >= count, currentIDs.prefix(count).elementsEqual(setup.cardIDs.prefix(count)) else {
            throw SessionSetupError.selectionUnavailable
        }
        guard snapshot.activeSession == nil || replaceExisting else { return .requiresConfirmation }
        let session = try StudySession(
            id: idGenerator.newID(), mode: setup.mode,
            selectedGroup: setup.focus, selectedCategory: setup.category,
            cardIDs: Array(currentIDs.prefix(count))
        )
        snapshot.activeSession = session
        try await learning.replace(with: snapshot)
        return .started(session)
    }
}

private enum SessionCardOrdering {
    static func orderedIDs(mode: SessionMode, focus: TravelFocus?, category: SignCategory?,
                           bundled: [SignCard], snapshot: LearningSnapshot) -> [CardID] {
        let all = bundled + snapshot.personalCards
        switch mode {
        case .personal:
            return unique(snapshot.personalCards.map(\.id))
        case .review:
            return unique(all.filter { snapshot.progress[$0.id]?.needsReview == true }
                .sorted { older($0, than: $1, progress: snapshot.progress) }.map(\.id))
        case .general:
            let scoped = uniqueCards(all.filter { card in
                if let category { return card.category == category }
                if let focus, focus != .allSigns { return card.category.group == focus }
                return true
            })
            let needsReview = scoped.filter { snapshot.progress[$0.id]?.needsReview == true }
                .sorted { older($0, than: $1, progress: snapshot.progress) }
            let unseen = scoped.filter { snapshot.progress[$0.id] == nil }
                .sorted { ($0.ordinal ?? Int.max, $0.id) < ($1.ordinal ?? Int.max, $1.id) }
            let known = scoped.filter { snapshot.progress[$0.id]?.choice == .known }
                .sorted { older($0, than: $1, progress: snapshot.progress) }
            return (needsReview + unseen + known).map(\.id)
        }
    }

    private static func older(_ lhs: SignCard, than rhs: SignCard,
                              progress: [CardID: LearningProgress]) -> Bool {
        let left = progress[lhs.id]?.answeredAt ?? .distantFuture
        let right = progress[rhs.id]?.answeredAt ?? .distantFuture
        return left == right ? lhs.id < rhs.id : left < right
    }

    private static func uniqueCards(_ cards: [SignCard]) -> [SignCard] {
        var seen = Set<CardID>()
        return cards.filter { seen.insert($0.id).inserted }
    }

    private static func unique(_ ids: [CardID]) -> [CardID] {
        var seen = Set<CardID>()
        return ids.filter { seen.insert($0).inserted }
    }
}
