import SwiftUI
import SignBySignCore
import SignBySignPersistence
import SignBySignDesignSystem

@main
struct SignBySignApp: App {
    private let composition: AppCompositionRoot

    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ui-testing-reset") {
            UserDefaults.standard.removeObject(forKey: UserDefaultsPreferencesRepository.storageKey)
            if let support = FileManager.default.urls(for: .applicationSupportDirectory,
                                                      in: .userDomainMask).first {
                try? FileManager.default.removeItem(at: support.appendingPathComponent("SignBySign/learning.json"))
            }
        }
        #endif
        composition = .live
    }

    var body: some Scene {
        WindowGroup {
            if ProcessInfo.processInfo.arguments.contains("-design-system-preview") {
                DesignSystemPreview()
            } else {
                LaunchView(loadInitialDestination: composition.loadInitialDestination,
                           loadAppSettings: composition.loadAppSettings,
                           changeAppSettings: composition.changeAppSettings,
                           resetLearningHistory: composition.resetLearningHistory,
                           beginCameraCapture: composition.beginCameraCapture,
                           preparePersonalPhoto: composition.preparePersonalPhoto,
                           savePersonalSign: composition.savePersonalSign,
                           signAnalysisFlow: composition.signAnalysisFlow,
                           offlineTextCandidates: composition.offlineTextCandidates,
                           personalPhotoStorage: composition.personalPhotoStorage,
                           loadPersonalSigns: composition.loadPersonalSigns,
                           editPersonalSign: composition.editPersonalSign,
                           deletePersonalSign: composition.deletePersonalSign,
                           cleanupOrphanedPersonalPhotos: composition.cleanupOrphanedPersonalPhotos,
                           completeOnboarding: composition.completeOnboarding,
                           onboardingPhotoURL: composition.onboardingPhotoURL,
                           loadHomeOverview: composition.loadHomeOverview,
                           selectHomeScope: composition.selectHomeScope,
                           prepareStudySession: composition.prepareStudySession,
                           startStudySession: composition.startStudySession,
                           loadStudyDeck: composition.loadStudyDeck,
                           answerStudyCard: composition.answerStudyCard,
                           loadExplanation: composition.loadExplanation,
                           explanationActions: composition.explanationActions,
                           loadCompletionOverview: composition.loadCompletionOverview,
                           loadReviewOverview: composition.loadReviewOverview,
                           mediaLocator: composition.mediaLocator,
                           pronunciationPlayer: composition.pronunciationPlayer)
            }
        }
    }
}

private struct LaunchView: View {
    let loadInitialDestination: LoadInitialDestination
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
    let mediaLocator: StudyMediaLocator
    let pronunciationPlayer: any PronunciationPlaying

    @State private var destination: LaunchDestination?
    @State private var failureKey: String?
    @State private var loadAttempt = 0
    @State private var appearance: Appearance = .light
    @State private var palette: ThemePalette = .pink
    @State private var language: AppLanguage = .en
    @State private var isStarting = false

    private var theme: SignTheme { SignTheme(appearance: appearance, palette: palette) }

    var body: some View {
        Group {
            if let failureKey {
                launchError(failureKey)
            } else if let destination {
                switch destination {
                case .onboarding:
                    OnboardingView(theme: theme, photoURL: onboardingPhotoURL,
                                   isStarting: isStarting, errorKey: onboardingErrorKey) {
                        startLearning()
                    }
                case .home:
                    AppShellView(theme: theme,
                                 loadAppSettings: loadAppSettings,
                                 changeAppSettings: changeAppSettings,
                                 resetLearningHistory: resetLearningHistory,
                                 beginCameraCapture: beginCameraCapture,
                                 preparePersonalPhoto: preparePersonalPhoto,
                                 savePersonalSign: savePersonalSign,
                                 signAnalysisFlow: signAnalysisFlow,
                                 offlineTextCandidates: offlineTextCandidates,
                                 personalPhotoStorage: personalPhotoStorage,
                                 loadPersonalSigns: loadPersonalSigns,
                                 editPersonalSign: editPersonalSign,
                                 deletePersonalSign: deletePersonalSign,
                                 cleanupOrphanedPersonalPhotos: cleanupOrphanedPersonalPhotos,
                                 onSettingsChanged: { updated in
                                     appearance = updated.appearance
                                     palette = updated.palette
                                     language = updated.language
                                 },
                                 loadHomeOverview: loadHomeOverview, selectHomeScope: selectHomeScope,
                                 prepareStudySession: prepareStudySession, startStudySession: startStudySession,
                                 loadStudyDeck: loadStudyDeck, mediaLocator: mediaLocator,
                                 pronunciationPlayer: pronunciationPlayer,
                                 answerStudyCard: answerStudyCard,
                                 loadExplanation: loadExplanation,
                                 explanationActions: explanationActions,
                                 loadCompletionOverview: loadCompletionOverview,
                                 loadReviewOverview: loadReviewOverview)
                }
            } else {
                ProgressView()
                    .accessibilityIdentifier("launch.loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(SignScreenBackground(theme: theme))
            }
        }
        .preferredColorScheme(appearance == .dark ? .dark : .light)
        .environment(\.locale, Locale(identifier: language.rawValue))
        .task(id: loadAttempt) {
            destination = nil
            failureKey = nil
            onboardingErrorKey = nil
            do {
                try await personalPhotoStorage.cleanupAbandonedDrafts()
                let loadedDestination = try await loadInitialDestination.execute()
                try? await cleanupOrphanedPersonalPhotos.execute()
                let settings = try await loadAppSettings.execute()
                appearance = settings.appearance
                palette = settings.palette
                language = settings.language
                destination = loadedDestination
            } catch PersistenceError.corruptSnapshot {
                failureKey = "launch.error.corruptSnapshot"
            } catch PersistenceError.corruptPreferences {
                failureKey = "launch.error.corruptPreferences"
            } catch PersistenceError.unsupportedSchema {
                failureKey = "launch.error.unsupportedSchema"
            } catch {
                failureKey = "launch.error.generic"
            }
        }
    }

    @State private var onboardingErrorKey: String?

    private func launchError(_ key: String) -> some View {
        VStack(spacing: 16) {
            Text("brand.title").font(SignType.title)
            Text(LocalizedStringKey(key)).accessibilityIdentifier("launch.error")
            SignSecondaryButton("common.retry", theme: theme) { loadAttempt += 1 }
                .accessibilityIdentifier("launch.retry")
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(theme.ink.color)
        .background(SignScreenBackground(theme: theme))
    }

    private func startLearning() {
        guard !isStarting else { return }
        isStarting = true
        onboardingErrorKey = nil
        Task {
            defer { isStarting = false }
            do {
                try await completeOnboarding.execute()
                destination = .home
            } catch PersistenceError.corruptPreferences {
                onboardingErrorKey = "launch.error.corruptPreferences"
            } catch PersistenceError.unsupportedSchema {
                onboardingErrorKey = "launch.error.unsupportedSchema"
            } catch {
                onboardingErrorKey = "onboarding.error.save"
            }
        }
    }
}
