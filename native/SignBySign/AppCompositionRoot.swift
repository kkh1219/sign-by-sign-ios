import SignBySignCore

struct AppCompositionRoot {
    let loadInitialDestination: LoadInitialDestination

    init(onboardingStatus: any OnboardingStatusReading) {
        loadInitialDestination = LoadInitialDestination(status: onboardingStatus)
    }

    static var live: AppCompositionRoot {
        AppCompositionRoot(onboardingStatus: InitialDevelopmentOnboardingStatus())
    }
}

/// Phase 3 replaces this adapter with persisted onboarding settings.
private struct InitialDevelopmentOnboardingStatus: OnboardingStatusReading {
    func hasCompletedOnboarding() async throws -> Bool { false }
}
