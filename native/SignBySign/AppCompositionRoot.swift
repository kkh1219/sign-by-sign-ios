import Foundation
import SignBySignCore
import SignBySignContent
import SignBySignPersistence

struct AppCompositionRoot {
    let loadInitialDestination: LoadInitialDestination
    let loadAppearance: LoadAppearance
    let catalog: any CatalogRepository
    let clock: any Clock
    let idGenerator: any IDGenerator

    init(
        onboardingStatus: any OnboardingStatusReading,
        preferences: any PreferencesRepository,
        catalog: any CatalogRepository,
        clock: any Clock,
        idGenerator: any IDGenerator
    ) {
        loadInitialDestination = LoadInitialDestination(status: onboardingStatus)
        loadAppearance = LoadAppearance(preferences: preferences)
        self.catalog = catalog
        self.clock = clock
        self.idGenerator = idGenerator
    }

    init(
        learning: any LearningRepository,
        preferences: any PreferencesRepository,
        catalog: any CatalogRepository,
        clock: any Clock,
        idGenerator: any IDGenerator
    ) {
        self.init(
            onboardingStatus: PersistedOnboardingStatus(learning: learning, preferences: preferences),
            preferences: preferences,
            catalog: catalog,
            clock: clock, idGenerator: idGenerator
        )
    }

    static var live: AppCompositionRoot {
        let clock = SystemClock()
        let idGenerator = SystemIDGenerator()
        guard let support = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        ).first else {
            return AppCompositionRoot(
                onboardingStatus: UnavailableOnboardingStatus(),
                preferences: UserDefaultsPreferencesRepository(),
                catalog: BundledCatalogRepository.bundled(),
                clock: clock, idGenerator: idGenerator
            )
        }
        let url = support.appendingPathComponent("SignBySign/learning.json")
        return AppCompositionRoot(
            learning: FileLearningRepository(store: FileSnapshotDataStore(url: url)),
            preferences: UserDefaultsPreferencesRepository(),
            catalog: BundledCatalogRepository.bundled(),
            clock: clock, idGenerator: idGenerator
        )
    }
}

private struct UnavailableOnboardingStatus: OnboardingStatusReading {
    func hasCompletedOnboarding() async throws -> Bool {
        throw PersistenceError.storageUnavailable
    }
}
