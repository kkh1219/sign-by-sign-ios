public enum LaunchDestination: Equatable, Sendable {
    case onboarding
    case home
}

public protocol OnboardingStatusReading: Sendable {
    func hasCompletedOnboarding() async throws -> Bool
}

public struct LoadInitialDestination: Sendable {
    private let status: any OnboardingStatusReading

    public init(status: any OnboardingStatusReading) {
        self.status = status
    }

    public func execute() async throws -> LaunchDestination {
        try await status.hasCompletedOnboarding() ? .home : .onboarding
    }
}
