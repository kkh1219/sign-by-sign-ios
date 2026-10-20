import Foundation

public enum AnswerStudyCardError: Error, Equatable, Sendable {
    case busy
    case staleSession
}

public enum AnswerStudyCardOutcome: Equatable, Sendable {
    case nextCard(StudySession)
    case explanation(StudySession)
    case completed(SessionSummary)
}

public actor AnswerStudyCard {
    private let learning: any LearningRepository
    private let clock: any Clock
    private var isCommitting = false

    public init(learning: any LearningRepository, clock: any Clock) {
        self.learning = learning
        self.clock = clock
    }

    public func execute(expected: StudySession, choice: StudyChoice) async throws -> AnswerStudyCardOutcome {
        guard !isCommitting else { throw AnswerStudyCardError.busy }
        isCommitting = true
        defer { isCommitting = false }

        var snapshot = try await learning.load()
        guard let active = snapshot.activeSession, active == expected,
              active.phase == .card else { throw AnswerStudyCardError.staleSession }

        let cardID = active.currentCardID
        var responses = active.responses
        responses[cardID] = choice
        snapshot.progress[cardID] = LearningProgress(choice: choice, answeredAt: clock.now())

        let outcome: AnswerStudyCardOutcome
        if choice == .unknown {
            let next = try active.replacingState(
                index: active.index, phase: .explanation,
                responses: responses, autoPlayedIDs: active.autoPlayedIDs
            )
            snapshot.activeSession = next
            outcome = .explanation(next)
        } else if active.index + 1 < active.cardIDs.count {
            let next = try active.replacingState(
                index: active.index + 1, phase: .card,
                responses: responses, autoPlayedIDs: active.autoPlayedIDs
            )
            snapshot.activeSession = next
            outcome = .nextCard(next)
        } else {
            let known = responses.values.filter { $0 == .known }.count
            let summary = try SessionSummary(
                completed: active.cardIDs.count,
                known: known,
                unknown: active.cardIDs.count - known,
                reviewCardIDs: Array(active.cardIDs.filter { responses[$0] == .unknown }.prefix(5))
            )
            snapshot.activeSession = nil
            snapshot.lastSummary = summary
            outcome = .completed(summary)
        }

        try await learning.replace(with: snapshot)
        return outcome
    }
}
