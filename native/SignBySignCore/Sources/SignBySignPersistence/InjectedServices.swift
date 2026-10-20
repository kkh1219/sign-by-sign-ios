import Foundation
import SignBySignCore

public struct PersistedOnboardingStatus: OnboardingStatusReading {
    private let learning: any LearningRepository
    private let preferences: any PreferencesRepository

    public init(learning: any LearningRepository, preferences: any PreferencesRepository) {
        self.learning = learning
        self.preferences = preferences
    }

    public func hasCompletedOnboarding() async throws -> Bool {
        _ = try await learning.load()
        return try await preferences.load().completedOnboarding
    }
}

public struct SystemClock: Clock {
    public init() {}
    public func now() -> Date { Date() }
}

public struct SystemIDGenerator: IDGenerator {
    public init() {}
    public func newID() -> UUID { UUID() }
}

public struct FixedClock: Clock {
    public let value: Date
    public init(value: Date) { self.value = value }
    public func now() -> Date { value }
}

public struct FixedIDGenerator: IDGenerator {
    public let value: UUID
    public init(value: UUID) { self.value = value }
    public func newID() -> UUID { value }
}
