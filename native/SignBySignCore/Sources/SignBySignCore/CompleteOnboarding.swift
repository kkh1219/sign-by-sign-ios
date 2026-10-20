public struct CompleteOnboarding: Sendable {
    private let preferences: any PreferencesRepository

    public init(preferences: any PreferencesRepository) {
        self.preferences = preferences
    }

    public func execute() async throws {
        var current = try await preferences.load()
        guard !current.completedOnboarding else { return }
        current.completedOnboarding = true
        try await preferences.replace(with: current)
    }
}
