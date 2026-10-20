import Testing
@testable import SignBySignCore

private struct StubOnboardingStatus: OnboardingStatusReading {
    let completed: Bool

    func hasCompletedOnboarding() async throws -> Bool { completed }
}

private struct FailingOnboardingStatus: OnboardingStatusReading {
    enum Failure: Error, Equatable { case unavailable }

    func hasCompletedOnboarding() async throws -> Bool { throw Failure.unavailable }
}

private actor RecoveringOnboardingStatus: OnboardingStatusReading {
    private var attempts = 0

    func hasCompletedOnboarding() async throws -> Bool {
        attempts += 1
        if attempts == 1 { throw FailingOnboardingStatus.Failure.unavailable }
        return true
    }
}

@Test func firstLaunchShowsOnboarding() async throws {
    let useCase = LoadInitialDestination(status: StubOnboardingStatus(completed: false))

    #expect(try await useCase.execute() == .onboarding)
}

@Test func returningUserGoesHome() async throws {
    let useCase = LoadInitialDestination(status: StubOnboardingStatus(completed: true))

    #expect(try await useCase.execute() == .home)
}

@Test func startupReadFailureIsNotMistakenForAFirstLaunch() async {
    let useCase = LoadInitialDestination(status: FailingOnboardingStatus())

    await #expect(throws: FailingOnboardingStatus.Failure.unavailable) {
        try await useCase.execute()
    }
}

@Test func startupCanBeRetriedAfterAReadFailure() async throws {
    let useCase = LoadInitialDestination(status: RecoveringOnboardingStatus())

    await #expect(throws: FailingOnboardingStatus.Failure.unavailable) {
        try await useCase.execute()
    }
    #expect(try await useCase.execute() == .home)
}
