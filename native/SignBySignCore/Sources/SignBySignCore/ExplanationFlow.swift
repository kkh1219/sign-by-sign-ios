import Foundation

public enum ExplanationMode: Equatable, Sendable {
    case session(StudySession)
    case readOnly(CardID)
}

public enum ExplanationFlowError: Error, Equatable, Sendable {
    case busy
    case staleSession
    case missingCard(CardID)
}

public struct ExplanationContent: Sendable {
    public let card: SignCard
    public let language: AppLanguage
    public let meaning: LocalizedMeaning?
    public let place: String?
    public let choice: StudyChoice?
    public let canChangeChoice: Bool
    public let shouldAutoPlay: Bool
}

public struct LoadExplanation: Sendable {
    private let catalog: any CatalogRepository
    private let learning: any LearningRepository
    private let preferences: any PreferencesRepository

    public init(catalog: any CatalogRepository, learning: any LearningRepository,
                preferences: any PreferencesRepository) {
        self.catalog = catalog
        self.learning = learning
        self.preferences = preferences
    }

    public func execute(mode: ExplanationMode) async throws -> ExplanationContent {
        async let bundled = catalog.loadBundledCards()
        async let saved = learning.load()
        async let settings = preferences.load()
        let snapshot = try await saved
        let preferencesValue = try await settings
        let cardID: CardID
        let choice: StudyChoice?
        let canChangeChoice: Bool
        let shouldAutoPlay: Bool
        switch mode {
        case .session(let session):
            guard snapshot.activeSession == session, session.phase == .explanation else {
                throw ExplanationFlowError.staleSession
            }
            cardID = session.currentCardID
            choice = session.responses[cardID]
            canChangeChoice = true
            shouldAutoPlay = preferencesValue.autoPlay && !session.autoPlayedIDs.contains(cardID)
        case .readOnly(let id):
            cardID = id
            choice = snapshot.progress[id]?.choice
            canChangeChoice = false
            shouldAutoPlay = false
        }
        let loadedBundled = try await bundled
        let all = loadedBundled + snapshot.personalCards
        guard let card = all.first(where: { $0.id == cardID }) else {
            throw ExplanationFlowError.missingCard(cardID)
        }
        return ExplanationContent(
            card: card, language: preferencesValue.language,
            meaning: card.meaning(for: preferencesValue.language),
            place: card.place(for: preferencesValue.language),
            choice: choice, canChangeChoice: canChangeChoice,
            shouldAutoPlay: shouldAutoPlay
        )
    }
}

public enum ExplanationAdvanceOutcome: Equatable, Sendable {
    case nextCard(StudySession)
    case completed(SessionSummary)
}

public actor ExplanationActions {
    private let learning: any LearningRepository
    private let preferences: any PreferencesRepository
    private let clock: any Clock
    private var isCommitting = false

    public init(learning: any LearningRepository, preferences: any PreferencesRepository,
                clock: any Clock) {
        self.learning = learning
        self.preferences = preferences
        self.clock = clock
    }

    public func changeChoice(expected: StudySession, to choice: StudyChoice) async throws -> StudySession {
        guard !isCommitting else { throw ExplanationFlowError.busy }
        isCommitting = true
        defer { isCommitting = false }
        var snapshot = try await learning.load()
        let active = try currentExplanation(in: snapshot, expected: expected)
        let cardID = active.currentCardID
        guard active.responses[cardID] != choice else { return active }
        var responses = active.responses
        responses[cardID] = choice
        let updated = try active.replacingState(
            index: active.index, phase: .explanation,
            responses: responses, autoPlayedIDs: active.autoPlayedIDs
        )
        snapshot.progress[cardID] = LearningProgress(choice: choice, answeredAt: clock.now())
        snapshot.activeSession = updated
        try await learning.replace(with: snapshot)
        return updated
    }

    public func advance(expected: StudySession) async throws -> ExplanationAdvanceOutcome {
        guard !isCommitting else { throw ExplanationFlowError.busy }
        isCommitting = true
        defer { isCommitting = false }
        var snapshot = try await learning.load()
        let active = try currentExplanation(in: snapshot, expected: expected)
        let outcome: ExplanationAdvanceOutcome
        if active.index + 1 < active.cardIDs.count {
            let next = try active.replacingState(
                index: active.index + 1, phase: .card,
                responses: active.responses, autoPlayedIDs: active.autoPlayedIDs
            )
            snapshot.activeSession = next
            outcome = .nextCard(next)
        } else {
            let known = active.responses.values.filter { $0 == .known }.count
            let summary = try SessionSummary(
                completed: active.cardIDs.count, known: known,
                unknown: active.cardIDs.count - known,
                reviewCardIDs: Array(active.cardIDs.filter { active.responses[$0] == .unknown }.prefix(5))
            )
            snapshot.activeSession = nil
            snapshot.lastSummary = summary
            outcome = .completed(summary)
        }
        try await learning.replace(with: snapshot)
        return outcome
    }

    public func claimAutoPlay(expected: StudySession) async throws -> StudySession? {
        guard !isCommitting else { throw ExplanationFlowError.busy }
        isCommitting = true
        defer { isCommitting = false }
        guard try await preferences.load().autoPlay else { return nil }
        var snapshot = try await learning.load()
        let active = try currentExplanation(in: snapshot, expected: expected)
        let cardID = active.currentCardID
        guard !active.autoPlayedIDs.contains(cardID) else { return nil }
        var played = active.autoPlayedIDs
        played.insert(cardID)
        let updated = try active.replacingState(
            index: active.index, phase: .explanation,
            responses: active.responses, autoPlayedIDs: played
        )
        snapshot.activeSession = updated
        try await learning.replace(with: snapshot)
        return updated
    }

    private func currentExplanation(in snapshot: LearningSnapshot,
                                    expected: StudySession) throws -> StudySession {
        guard let active = snapshot.activeSession, active == expected,
              active.phase == .explanation else { throw ExplanationFlowError.staleSession }
        return active
    }
}

public struct ExplanationSwipePolicy: Sendable {
    public let minimumDistance: Double
    public let verticalDominance: Double

    public init(minimumDistance: Double = 110, verticalDominance: Double = 1.5) {
        self.minimumDistance = minimumDistance
        self.verticalDominance = verticalDominance
    }

    public func shouldAdvance(horizontal: Double, vertical: Double,
                              startedNearBottom: Bool) -> Bool {
        startedNearBottom && horizontal.isFinite && vertical.isFinite &&
        vertical <= -minimumDistance && abs(vertical) > abs(horizontal) * verticalDominance
    }
}
