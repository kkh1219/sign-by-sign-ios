import Foundation
import SignBySignCore
import SignBySignContent
import SignBySignPersistence

struct AppCompositionRoot {
    let loadInitialDestination: LoadInitialDestination
    let loadAppearance: LoadAppearance
    let completeOnboarding: CompleteOnboarding
    let onboardingPhotoURL: URL?
    let catalog: any CatalogRepository
    let clock: any Clock
    let idGenerator: any IDGenerator

    init(
        onboardingStatus: any OnboardingStatusReading,
        preferences: any PreferencesRepository,
        onboardingPhotoURL: URL?,
        catalog: any CatalogRepository,
        clock: any Clock,
        idGenerator: any IDGenerator
    ) {
        loadInitialDestination = LoadInitialDestination(status: onboardingStatus)
        loadAppearance = LoadAppearance(preferences: preferences)
        completeOnboarding = CompleteOnboarding(preferences: preferences)
        self.onboardingPhotoURL = onboardingPhotoURL
        self.catalog = catalog
        self.clock = clock
        self.idGenerator = idGenerator
    }

    init(
        learning: any LearningRepository,
        preferences: any PreferencesRepository,
        onboardingPhotoURL: URL?,
        catalog: any CatalogRepository,
        clock: any Clock,
        idGenerator: any IDGenerator
    ) {
        self.init(
            onboardingStatus: PersistedOnboardingStatus(learning: learning, preferences: preferences),
            preferences: preferences,
            onboardingPhotoURL: onboardingPhotoURL,
            catalog: catalog,
            clock: clock, idGenerator: idGenerator
        )
    }

    static var live: AppCompositionRoot {
        let clock = SystemClock()
        let idGenerator = SystemIDGenerator()
        let catalog = BundledCatalogRepository.bundled()
        let onboardingPhotoURL = catalog.resourceURL(for: "signs/takeout.jpg")
        guard let support = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        ).first else {
            return AppCompositionRoot(
                onboardingStatus: UnavailableOnboardingStatus(),
                preferences: UserDefaultsPreferencesRepository(),
                onboardingPhotoURL: onboardingPhotoURL,
                catalog: catalog,
                clock: clock, idGenerator: idGenerator
            )
        }
        let url = support.appendingPathComponent("SignBySign/learning.json")
        return AppCompositionRoot(
            learning: FileLearningRepository(store: FileSnapshotDataStore(url: url)),
            preferences: UserDefaultsPreferencesRepository(),
            onboardingPhotoURL: onboardingPhotoURL,
            catalog: catalog,
            clock: clock, idGenerator: idGenerator
        )
    }
}

private struct UnavailableOnboardingStatus: OnboardingStatusReading {
    func hasCompletedOnboarding() async throws -> Bool {
        throw PersistenceError.storageUnavailable
    }
}
