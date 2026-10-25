import Foundation
import SignBySignCore
import SignBySignContent
import SignBySignPersistence
import SignBySignNetwork
import SignBySignVision

@MainActor
struct AppCompositionRoot {
    let loadInitialDestination: LoadInitialDestination
    let loadAppearance: LoadAppearance
    let completeOnboarding: CompleteOnboarding
    let onboardingPhotoURL: URL?
    let loadHomeOverview: LoadHomeOverview
    let selectHomeScope: SelectHomeScope
    let prepareStudySession: PrepareStudySession
    let startStudySession: StartStudySession
    let loadStudyDeck: LoadStudyDeck
    let answerStudyCard: AnswerStudyCard
    let loadExplanation: LoadExplanation
    let explanationActions: ExplanationActions
    let loadCompletionOverview: LoadCompletionOverview
    let loadReviewOverview: LoadReviewOverview
    let loadAppSettings: LoadAppSettings
    let changeAppSettings: ChangeAppSettings
    let resetLearningHistory: ResetLearningHistory
    let beginCameraCapture: BeginCameraCapture
    let preparePersonalPhoto: PreparePersonalPhoto
    let savePersonalSign: SavePersonalSign
    let signAnalysisFlow: SignAnalysisFlow
    let offlineTextCandidates: LoadOfflineTextCandidates
    let personalPhotoStorage: any PersonalPhotoStoring
    let loadPersonalSigns: LoadPersonalSigns
    let editPersonalSign: EditPersonalSign
    let deletePersonalSign: DeletePersonalSign
    let cleanupOrphanedPersonalPhotos: CleanupOrphanedPersonalPhotos
    let mediaLocator: StudyMediaLocator
    let pronunciationPlayer: any PronunciationPlaying
    let catalog: any CatalogRepository
    let clock: any Clock
    let idGenerator: any IDGenerator

    init(
        onboardingStatus: any OnboardingStatusReading,
        learning: any LearningRepository,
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
        loadHomeOverview = LoadHomeOverview(catalog: catalog, learning: learning, preferences: preferences)
        selectHomeScope = SelectHomeScope(preferences: preferences)
        prepareStudySession = PrepareStudySession(catalog: catalog, learning: learning, preferences: preferences)
        startStudySession = StartStudySession(catalog: catalog, learning: learning, idGenerator: idGenerator)
        loadStudyDeck = LoadStudyDeck(catalog: catalog, learning: learning, preferences: preferences)
        answerStudyCard = AnswerStudyCard(learning: learning, clock: clock)
        loadExplanation = LoadExplanation(catalog: catalog, learning: learning, preferences: preferences)
        explanationActions = ExplanationActions(learning: learning, preferences: preferences, clock: clock)
        loadCompletionOverview = LoadCompletionOverview(catalog: catalog, learning: learning)
        loadReviewOverview = LoadReviewOverview(catalog: catalog, learning: learning,
                                               preferences: preferences)
        loadAppSettings = LoadAppSettings(preferences: preferences)
        changeAppSettings = ChangeAppSettings(preferences: preferences)
        resetLearningHistory = ResetLearningHistory(learning: learning)
        beginCameraCapture = BeginCameraCapture(access: SystemCameraAccess())
        loadPersonalSigns = LoadPersonalSigns(learning: learning)
        let bundled = (catalog as? BundledCatalogRepository) ?? .bundled()
        let support = FileManager.default.urls(for: .applicationSupportDirectory,
                                                in: .userDomainMask).first
        if let support {
            personalPhotoStorage = FilePersonalPhotoStore(
                rootURL: support.appendingPathComponent("SignBySign", isDirectory: true)
            )
        } else {
            personalPhotoStorage = UnavailablePersonalPhotoStore()
        }
        editPersonalSign = EditPersonalSign(learning: learning)
        deletePersonalSign = DeletePersonalSign(learning: learning, photos: personalPhotoStorage)
        cleanupOrphanedPersonalPhotos = CleanupOrphanedPersonalPhotos(
            learning: learning, photos: personalPhotoStorage)
        preparePersonalPhoto = PreparePersonalPhoto(normalizer: UIImagePhotoNormalizer(),
                                                    storage: personalPhotoStorage,
                                                    idGenerator: idGenerator)
        savePersonalSign = SavePersonalSign(learning: learning, catalog: catalog,
                                            photos: personalPhotoStorage,
                                            idGenerator: idGenerator, clock: clock)
        let endpointValue = Bundle.main.object(forInfoDictionaryKey: "SIGN_ANALYSIS_BASE_URL") as? String
        let endpoint = endpointValue.flatMap(URL.init(string:))
        let analyzer: any SignAnalyzer
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ui-testing-analysis-success") {
            analyzer = CannedSignAnalyzer()
        } else if ProcessInfo.processInfo.arguments.contains("-ui-testing-analysis-unknown") {
            analyzer = CannedUnknownSignAnalyzer()
        } else {
            analyzer = endpoint.map { URLSessionSignAnalyzer(endpoint: $0) }
                ?? UnavailableSignAnalyzer()
        }
        #else
        analyzer = endpoint.map { URLSessionSignAnalyzer(endpoint: $0) }
            ?? UnavailableSignAnalyzer()
        #endif
        signAnalysisFlow = SignAnalysisFlow(analyzer: analyzer, idGenerator: idGenerator)
        offlineTextCandidates = LoadOfflineTextCandidates(recognizer: VisionKoreanTextRecognizer())
        mediaLocator = StudyMediaLocator(
            catalog: bundled,
            personalPhotosURL: support?.appendingPathComponent("SignBySign/photos", isDirectory: true)
        )
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ui-testing-audio-fail") {
            pronunciationPlayer = UnavailablePronunciationPlayer()
        } else {
            pronunciationPlayer = NativePronunciationPlayer(audioURL: { bundled.resourceURL(for: $0) })
        }
        #else
        pronunciationPlayer = NativePronunciationPlayer(audioURL: { bundled.resourceURL(for: $0) })
        #endif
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
            learning: learning,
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
                learning: UnavailableLearningRepository(),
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

private struct UnavailableSignAnalyzer: SignAnalyzer {
    func analyze(_ request: SignAnalysisRequest) async throws -> SignAnalysisResult {
        throw SignAnalysisError.unavailable
    }
}

#if DEBUG
private struct CannedSignAnalyzer: SignAnalyzer {
    func analyze(_ request: SignAnalysisRequest) async throws -> SignAnalysisResult {
        SignAnalysisResult(
            requestID: request.requestID, found: true, korean: "출구", category: .transport,
            alternatives: ["입구"], uncertain: true, uncertaintyReason: "Small text",
            localized: [.en: SignAnalysisMeaning(meaning: "Exit", context: "Leave here."),
                        .ja: SignAnalysisMeaning(meaning: "出口", context: "ここから出られます。")]
        )
    }
}

private struct CannedUnknownSignAnalyzer: SignAnalyzer {
    func analyze(_ request: SignAnalysisRequest) async throws -> SignAnalysisResult {
        SignAnalysisResult(
            requestID: request.requestID, found: true, korean: "HANJUNGSUN", category: nil,
            alternatives: [], uncertain: true,
            uncertaintyReason: "The photo does not confirm the type of business.",
            localized: [
                .en: SignAnalysisMeaning(meaning: "HANJUNGSUN",
                                         context: "The photo does not show what this shop offers."),
                .ja: SignAnalysisMeaning(meaning: "HANJUNGSUN",
                                         context: "写真だけでは業種を確認できません。")
            ], businessName: "HANJUNGSUN"
        )
    }
}
#endif

private struct UnavailableLearningRepository: LearningRepository {
    func load() async throws -> LearningSnapshot { throw PersistenceError.storageUnavailable }
    func replace(with snapshot: LearningSnapshot) async throws { throw PersistenceError.storageUnavailable }
}

private struct UnavailableOnboardingStatus: OnboardingStatusReading {
    func hasCompletedOnboarding() async throws -> Bool {
        throw PersistenceError.storageUnavailable
    }
}

private actor UnavailablePersonalPhotoStore: PersonalPhotoStoring {
    func stage(_ data: Data, named name: String) throws { throw PersistenceError.storageUnavailable }
    func commitDraft(named name: String) throws { throw PersistenceError.storageUnavailable }
    func restoreDraft(named name: String) throws { throw PersistenceError.storageUnavailable }
    func discardDraft(named name: String) throws { throw PersistenceError.storageUnavailable }
    func deletePhoto(named name: String) throws { throw PersistenceError.storageUnavailable }
    func cleanupOrphanedPhotos(keeping names: Set<String>) throws { throw PersistenceError.storageUnavailable }
    func draftURL(named name: String) -> URL { URL(fileURLWithPath: "/dev/null") }
    func photoURL(named name: String) -> URL { URL(fileURLWithPath: "/dev/null") }
    func cleanupAbandonedDrafts() throws { throw PersistenceError.storageUnavailable }
}
