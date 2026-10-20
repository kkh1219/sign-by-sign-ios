public struct LoadAppearance: Sendable {
    private let preferences: any PreferencesRepository

    public init(preferences: any PreferencesRepository) {
        self.preferences = preferences
    }

    public func execute() async throws -> Appearance {
        try await preferences.load().appearance
    }
}
