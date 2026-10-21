import SwiftUI
import SignBySignCore
import SignBySignDesignSystem

struct AppShellView: View {
    @Environment(\.locale) private var locale
    let theme: SignTheme
    let homeHeroPhotoURL: URL?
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
    let onSettingsChanged: (AppPreferences) -> Void
    let loadHomeOverview: LoadHomeOverview
    let selectHomeScope: SelectHomeScope
    let prepareStudySession: PrepareStudySession
    let startStudySession: StartStudySession
    let loadStudyDeck: LoadStudyDeck
    let mediaLocator: StudyMediaLocator
    let pronunciationPlayer: any PronunciationPlaying
    let answerStudyCard: AnswerStudyCard
    let loadExplanation: LoadExplanation
    let explanationActions: ExplanationActions
    let loadCompletionOverview: LoadCompletionOverview
    let loadReviewOverview: LoadReviewOverview
    @State private var navigation = ShellNavigation()
    @State private var preparedSession: PreparedStudySession?
    @State private var activeSession: StudySession?
    @State private var detailCardID: CardID?
    @State private var zoomCard: SignCard?
    @State private var captureDraft: PersonalPhotoDraft?
    @State private var setupNotice: String?
    @State private var isOpeningSetup = false
    @ScaledMetric(relativeTo: .caption) private var scaledTabSize = 11

    var body: some View {
        Group {
            if navigation.showsTabBar {
                tabPage
            } else {
                immersivePage
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if navigation.showsTabBar { tabBar }
        }
        .background(SignScreenBackground(theme: theme))
        .foregroundStyle(theme.ink.color)
        .alert("sessionSetup.notice.title", isPresented: Binding(
            get: { setupNotice != nil }, set: { if !$0 { setupNotice = nil } }
        )) {
            Button("common.close", role: .cancel) { setupNotice = nil }
        } message: { Text(LocalizedStringKey(setupNotice ?? "")) }
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-shell-route-preview-card") {
                navigation.push(.card)
            } else if ProcessInfo.processInfo.arguments.contains("-shell-route-preview-explanation") {
                navigation.push(.explanation)
            }
            #endif
        }
    }

    private var tabPage: some View {
        Group {
            if navigation.selectedTab == .learn {
                HomeView(theme: theme, heroPhotoURL: homeHeroPhotoURL,
                         loadOverview: loadHomeOverview, selectScope: selectHomeScope,
                         changeSettings: changeAppSettings, onSettingsChanged: onSettingsChanged,
                         onPractice: { openSetup(.general) },
                         onReview: { navigation.select(.review) },
                         onResume: { session in
                             activeSession = session
                             navigation.push(session.phase == .explanation ? .explanation : .card)
                         })
            } else if navigation.selectedTab == .review {
                ReviewView(theme: theme, loadOverview: loadReviewOverview,
                           photoURL: { mediaLocator.photoURL(for: $0) },
                           onDetail: { id in
                    detailCardID = id
                    navigation.push(.explanation)
                }, onPractice: { openSetup(.review) },
                           onLearn: { navigation.select(.learn) })
            } else if navigation.selectedTab == .capture {
                CaptureView(theme: theme, beginCameraCapture: beginCameraCapture,
                            preparePhoto: preparePersonalPhoto, onDraftPrepared: { draft in
                    captureDraft = draft
                    navigation.push(.analysis)
                })
            } else if navigation.selectedTab == .mySigns {
                MySignsView(theme: theme, loadSigns: loadPersonalSigns,
                            editSign: editPersonalSign, deleteSign: deletePersonalSign,
                            cleanupPhotos: cleanupOrphanedPersonalPhotos,
                            photoURL: { mediaLocator.photoURL(for: $0) },
                            onCapture: { navigation.select(.capture) },
                            onPractice: { openSetup(.personal) },
                            onDeleted: { id in
                                if activeSession?.cardIDs.contains(id) == true { activeSession = nil }
                                if preparedSession?.cardIDs.contains(id) == true {
                                    preparedSession = nil
                                }
                                if detailCardID == id { detailCardID = nil }
                                if zoomCard?.id == id { zoomCard = nil }
                            })
            } else if navigation.selectedTab == .settings {
                SettingsView(theme: theme, loadSettings: loadAppSettings,
                             changeSettings: changeAppSettings, resetHistory: resetLearningHistory,
                             onSettingsChanged: onSettingsChanged,
                             onHistoryReset: {
                    activeSession = nil
                    preparedSession = nil
                    detailCardID = nil
                    zoomCard = nil
                })
            } else {
                VStack(alignment: .leading, spacing: 12) {
                Text(title(for: navigation.currentScreen))
                    .font(SignType.title)
                    .accessibilityIdentifier("shell.screenTitle")
                if navigation.selectedTab == .review || navigation.selectedTab == .mySigns {
                    SignPrimaryButton(navigation.selectedTab == .review
                                      ? "sessionSetup.reviewAction" : "sessionSetup.personalAction",
                                      theme: theme) {
                        openSetup(navigation.selectedTab == .review ? .review : .personal)
                    }
                    .disabled(isOpeningSetup)
                    .accessibilityIdentifier("shell.practiceCurrentTab")
                }
                Spacer()
                }
                .padding(.horizontal, SignMetrics.horizontalInset)
                .padding(.top, 24)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }

    private var immersivePage: some View {
        Group {
            if navigation.currentScreen == .countPicker, let preparedSession {
                SessionSetupView(theme: theme, setup: preparedSession, startSession: startStudySession,
                                 onBack: { navigation.back() }, onStarted: { session in
                    activeSession = session
                    navigation.push(.card)
                })
            } else if navigation.currentScreen == .card, let activeSession {
                StudyCardView(theme: theme, session: activeSession, loadDeck: loadStudyDeck,
                              photoURL: { mediaLocator.photoURL(for: $0) },
                              onClose: { navigation.closeToLearn() },
                              onListen: { try pronunciationPlayer.play($0) },
                              onZoom: { card in zoomCard = card; navigation.push(.zoom) },
                              onAnswer: { decision in
                    try await answerStudyCard.execute(
                        expected: activeSession,
                        choice: decision == .review ? .unknown : .known
                    )
                }, onAnswered: { outcome in
                    switch outcome {
                    case .nextCard(let next): self.activeSession = next
                    case .explanation(let next):
                        self.activeSession = next
                        navigation.push(.explanation)
                    case .completed:
                        self.activeSession = nil
                        navigation.push(.summary)
                    }
                })
            } else if navigation.currentScreen == .explanation, let detailCardID {
                ExplanationView(theme: theme, mode: .readOnly(detailCardID),
                                load: loadExplanation, actions: explanationActions,
                                photoURL: { mediaLocator.photoURL(for: $0) },
                                onClose: { self.detailCardID = nil; navigation.back() },
                                onListen: { try pronunciationPlayer.play($0) },
                                onZoom: { card in zoomCard = card; navigation.push(.zoom) },
                                onSessionChanged: { _ in },
                                onAdvanced: { _ in },
                                onReadOnlyBack: { self.detailCardID = nil; navigation.back() })
            } else if navigation.currentScreen == .explanation, let activeSession {
                ExplanationView(theme: theme, mode: .session(activeSession),
                                load: loadExplanation, actions: explanationActions,
                                photoURL: { mediaLocator.photoURL(for: $0) },
                                onClose: { navigation.closeToLearn() },
                                onListen: { try pronunciationPlayer.play($0) },
                                onZoom: { card in zoomCard = card; navigation.push(.zoom) },
                                onSessionChanged: { self.activeSession = $0 },
                                onAdvanced: { outcome in
                    switch outcome {
                    case .nextCard(let next):
                        self.activeSession = next
                        navigation.back()
                        if navigation.currentScreen != .card { navigation.push(.card) }
                    case .completed:
                        self.activeSession = nil
                        navigation.push(.summary)
                    }
                }, onReadOnlyBack: { navigation.back() })
            } else if navigation.currentScreen == .zoom, let zoomCard {
                PhotoZoomView(card: zoomCard, photoURL: { mediaLocator.photoURL(for: $0) },
                              onClose: { self.zoomCard = nil; navigation.back() })
            } else if navigation.currentScreen == .summary {
                SummaryView(theme: theme, loadOverview: loadCompletionOverview,
                            onHome: { navigation.closeToLearn() },
                            onReview: { navigation.select(.review) })
            } else if navigation.currentScreen == .analysis, let captureDraft {
                CaptureDraftView(theme: theme, draft: captureDraft,
                                 analysisFlow: signAnalysisFlow,
                                 offlineTextCandidates: offlineTextCandidates,
                                 savePersonalSign: savePersonalSign,
                                 discardDraft: { try await preparePersonalPhoto.discard($0) },
                                 onDiscarded: {
                    self.captureDraft = nil
                    navigation.back()
                }, onSaved: { _ in
                    self.captureDraft = nil
                    navigation.select(.mySigns)
                })
                .id(captureDraft.fileName)
            } else {
                immersivePlaceholder
            }
        }
    }

    private var immersivePlaceholder: some View {
        VStack(spacing: 20) {
            HStack {
                Button {
                    switch navigation.currentScreen {
                    case .card, .explanation, .summary: navigation.closeToLearn()
                    default: navigation.back()
                    }
                } label: {
                    Image(systemName: closesToLearn ? "xmark" : "chevron.left")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                        .background(theme.secondaryFill.color, in: Circle())
                }
                .accessibilityLabel(Text(LocalizedStringKey(closesToLearn ? "common.close" : "common.back")))
                .accessibilityIdentifier("shell.dismiss")
                Spacer()
            }
            Text(title(for: navigation.currentScreen))
                .font(SignType.title)
                .frame(maxWidth: .infinity, alignment: .leading)
            if navigation.currentScreen == .card, let activeSession {
                Text(AppLocalization.position(activeSession.index + 1,
                                              total: activeSession.cardIDs.count,
                                              key: "study.signPosition", locale: locale))
                    .accessibilityIdentifier("session.currentProgress")
            }
            Spacer()
        }
        .padding(.horizontal, SignMetrics.horizontalInset)
        .padding(.top, 15)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func openSetup(_ mode: SessionMode) {
        guard !isOpeningSetup else { return }
        isOpeningSetup = true
        Task {
            defer { isOpeningSetup = false }
            do {
                let prepared = try await prepareStudySession.execute(mode: mode)
                guard !prepared.cardIDs.isEmpty else {
                    setupNotice = "sessionSetup.empty"
                    return
                }
                preparedSession = prepared
                navigation.push(.countPicker)
            } catch {
                setupNotice = "sessionSetup.error.load"
            }
        }
    }

    private var closesToLearn: Bool {
        switch navigation.currentScreen {
        case .card, .explanation, .summary: true
        default: false
        }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(MainTab.allCases, id: \.self) { tab in
                Button { navigation.select(tab) } label: {
                    VStack(spacing: 3) {
                        Image(systemName: icon(for: tab))
                            .font(.system(size: min(scaledTabSize + 7, 23), weight: .semibold))
                        Text(title(for: tab.screen))
                            .font(.system(size: min(scaledTabSize, 14), weight: .semibold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .foregroundStyle(navigation.selectedTab == tab ? theme.progressStart.color : theme.tabInactive.color)
                    .frame(maxWidth: .infinity, minHeight: 55)
                    .contentShape(Rectangle())
                }
                .buttonStyle(SignPressStyle())
                .accessibilityIdentifier("tab.\(tab.rawValue)")
                .accessibilityAddTraits(navigation.selectedTab == tab ? .isSelected : [])
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 6)
        .background(theme.tabSurface.color)
        .overlay(alignment: .top) { theme.cardBorder.color.frame(height: 1) }
    }

    private func title(for screen: AppScreen) -> LocalizedStringKey {
        switch screen {
        case .home: "tab.learn"
        case .capture: "tab.capture"
        case .mySigns: "tab.mySigns"
        case .review: "tab.review"
        case .settings: "tab.settings"
        case .countPicker: "home.practice"
        case .card: "shell.practice"
        case .explanation: "shell.explanation"
        case .summary: "shell.summary"
        case .zoom: "shell.zoom"
        case .analysis: "shell.analysis"
        case .onboarding: "onboarding.title"
        }
    }

    private func icon(for tab: MainTab) -> String {
        switch tab {
        case .learn: "house.fill"
        case .capture: "camera"
        case .mySigns: "rectangle.stack"
        case .review: "heart"
        case .settings: "gearshape"
        }
    }
}
