import SwiftUI
import SignBySignCore
import SignBySignDesignSystem

struct ExplanationView: View {
    @Environment(\.locale) private var locale
    let theme: SignTheme
    let mode: ExplanationMode
    let load: LoadExplanation
    let actions: ExplanationActions
    let photoURL: (PhotoReference) -> URL?
    let onClose: () -> Void
    let onListen: (SignCard) throws -> Void
    let onZoom: (SignCard) -> Void
    let onSessionChanged: (StudySession) -> Void
    let onAdvanced: (ExplanationAdvanceOutcome) -> Void
    let onReadOnlyBack: () -> Void

    @State private var content: ExplanationContent?
    @State private var loadFailed = false
    @State private var saveFailed = false
    @State private var audioFailed = false
    @State private var isBusy = false
    @State private var showsChoice = false
    @State private var bottomY: CGFloat = 0
    @State private var viewportHeight: CGFloat = 0
    @State private var startedNearBottom = false
    @State private var gestureHasStarted = false
    @State private var startedOnContent = false
    @State private var excludedRegions: [CGRect] = []

    private let swipePolicy = ExplanationSwipePolicy()

    var body: some View {
        VStack(spacing: 0) {
            header
            if let content {
                GeometryReader { viewport in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            photo(content.card)
                            details(content)
                            Color.clear.frame(height: 1)
                                .background(GeometryReader { marker in
                                    Color.clear.preference(
                                        key: ExplanationBottomKey.self,
                                        value: marker.frame(in: .named("explanationScroll")).maxY
                                    )
                                })
                        }
                        .padding(.bottom, 12)
                    }
                    .coordinateSpace(name: "explanationScroll")
                    .onPreferenceChange(ExplanationBottomKey.self) { bottomY = $0 }
                    .onPreferenceChange(ExplanationExcludedKey.self) { excludedRegions = $0 }
                    .simultaneousGesture(upSwipe)
                    .onAppear { viewportHeight = viewport.size.height }
                    .onChange(of: viewport.size.height) { viewportHeight = $0 }
                }
                if saveFailed { notice("study.saveError") }
                if audioFailed { notice("study.audioError") }
                footer(content)
            } else if loadFailed {
                VStack(spacing: 12) {
                    Text("explanation.loadError")
                    SignSecondaryButton("common.retry", theme: theme) { Task { await reload() } }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(.horizontal, SignMetrics.horizontalInset)
        .padding(.top, 12)
        .task(id: "\(mode)-\(locale.identifier)") { await reload() }
        .confirmationDialog("explanation.changeChoice", isPresented: $showsChoice) {
            Button("explanation.choiceUnknown") { changeChoice(.unknown) }
            Button("explanation.choiceKnown") { changeChoice(.known) }
            Button("common.cancel", role: .cancel) { }
        }
    }

    private var header: some View {
        HStack {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.headline)
                    .frame(width: 44, height: 44)
                    .background(theme.secondaryFill.color, in: Circle())
            }
            .accessibilityLabel(Text("common.close"))
            .accessibilityIdentifier("shell.dismiss")
            .disabled(isBusy)
            Spacer()
            Text("shell.explanation").font(SignType.label)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.bottom, 12)
    }

    private func photo(_ card: SignCard) -> some View {
        Button { onZoom(card) } label: {
            ZStack {
                theme.overlay.color
                if let url = photoURL(card.photo), let image = StudyPhotoCache.image(at: url) {
                    Image(uiImage: image).resizable().scaledToFit()
                } else {
                    Text("study.photoUnavailable").foregroundStyle(.white)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 285)
            .clipShape(RoundedRectangle(cornerRadius: SignMetrics.cardCornerRadius))
        }
        .buttonStyle(.plain)
        .background(excludedRegion)
        .accessibilityLabel(Text("study.signPhoto"))
        .accessibilityIdentifier("explanation.photo")
    }

    private func details(_ value: ExplanationContent) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 16) {
                if case .session = mode {
                    Text(value.choice == .known
                         ? "explanation.markedKnown" : "explanation.savedForReview")
                        .font(SignType.label)
                        .foregroundStyle(theme.progressStart.color)
                }
                Text(value.card.korean)
                    .font(SignType.title)
                    .koreanSpeech(value.card.korean, identifier: "explanation.korean")
                if let place = value.place {
                    Label(place, systemImage: "mappin.circle.fill")
                        .font(SignType.caption)
                }
                if let meaning = value.meaning, meaning.status != .missing {
                    Text(meaning.meaning)
                        .font(SignType.heading)
                        .accessibilityIdentifier("explanation.meaning")
                    if meaning.status == .aiDraft {
                        Text("mySigns.aiDraft").font(SignType.caption)
                            .foregroundStyle(theme.reviewIcon.color)
                    }
                    if !meaning.context.isEmpty {
                        Text(meaning.context)
                            .font(SignType.body)
                            .foregroundStyle(theme.muted.color)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Text("explanation.missingMeaning")
                        .font(SignType.body)
                        .foregroundStyle(theme.muted.color)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            Button {
                do { try onListen(value.card); audioFailed = false }
                catch { audioFailed = true }
            } label: {
                Label("explanation.hearIt", systemImage: "speaker.wave.2.fill")
                    .frame(minHeight: 44)
            }
            .accessibilityIdentifier("explanation.listen")
            .background(excludedRegion)
            if let choice = value.choice {
                HStack {
                    Text("explanation.currentChoice")
                    Text(choice == .known ? "explanation.choiceKnown" : "explanation.choiceUnknown")
                        .fontWeight(.semibold)
                    Spacer()
                }
                .font(SignType.label)
            }
            if value.canChangeChoice {
                Button("explanation.changeChoice") { showsChoice = true }
                    .frame(minHeight: 44)
                    .disabled(isBusy)
                    .accessibilityIdentifier("explanation.changeChoice")
                    .background(excludedRegion)
            }
            if case .session = mode {
                Text("explanation.swipeHint")
                    .font(SignType.caption)
                    .foregroundStyle(theme.muted.color)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func footer(_ value: ExplanationContent) -> some View {
        Group {
            if case .session(let session) = mode {
                SignPrimaryButton(session.index + 1 == session.cardIDs.count
                                  ? "study.finish" : "study.next", theme: theme) { advance() }
                    .accessibilityIdentifier("explanation.advance")
            } else {
                SignPrimaryButton("common.back", theme: theme, action: onReadOnlyBack)
                    .accessibilityIdentifier("explanation.back")
            }
        }
        .disabled(isBusy)
        .padding(.bottom, 10)
    }

    private var upSwipe: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                if !gestureHasStarted {
                    gestureHasStarted = true
                    // Capture the scroll position at the start, before the page can move.
                    startedOnContent = !excludedRegions.contains { $0.contains(value.startLocation) }
                    startedNearBottom = bottomY > 0 && viewportHeight > 0 &&
                        bottomY <= viewportHeight + 44
                }
            }
            .onEnded { value in
                let eligible = startedNearBottom
                startedNearBottom = false
                gestureHasStarted = false
                let allowed = startedOnContent
                startedOnContent = false
                guard case .session = mode, allowed, !isBusy, !showsChoice,
                      swipePolicy.shouldAdvance(
                        horizontal: Double(value.translation.width),
                        vertical: Double(value.translation.height),
                        startedNearBottom: eligible
                      ) else { return }
                advance()
            }
    }

    private var excludedRegion: some View {
        GeometryReader { geometry in
            Color.clear.preference(
                key: ExplanationExcludedKey.self,
                value: [geometry.frame(in: .named("explanationScroll"))]
            )
        }
    }

    private func notice(_ key: String) -> some View {
        Text(LocalizedStringKey(key))
            .font(SignType.caption)
            .foregroundStyle(theme.reviewIcon.color)
            .padding(.vertical, 5)
    }

    private func reload() async {
        content = nil
        loadFailed = false
        do {
            let loaded = try await load.execute(mode: mode)
            guard !Task.isCancelled else { return }
            content = loaded
            if loaded.shouldAutoPlay, case .session(let session) = mode {
                await autoPlay(card: loaded.card, session: session)
            }
        } catch {
            guard !Task.isCancelled else { return }
            loadFailed = true
        }
    }

    private func autoPlay(card: SignCard, session: StudySession) async {
        isBusy = true
        defer { isBusy = false }
        do {
            if let updated = try await actions.claimAutoPlay(expected: session) {
                onSessionChanged(updated)
                do { try onListen(card) }
                catch { audioFailed = true }
            }
        } catch {
            saveFailed = true
        }
    }

    private func changeChoice(_ choice: StudyChoice) {
        guard case .session(let session) = mode, !isBusy else { return }
        isBusy = true
        saveFailed = false
        Task { @MainActor in
            defer { isBusy = false }
            do {
                let updated = try await actions.changeChoice(expected: session, to: choice)
                onSessionChanged(updated)
            } catch { saveFailed = true }
        }
    }

    private func advance() {
        guard case .session(let session) = mode, !isBusy else { return }
        isBusy = true
        saveFailed = false
        Task { @MainActor in
            defer { isBusy = false }
            do { onAdvanced(try await actions.advance(expected: session)) }
            catch { saveFailed = true }
        }
    }
}

private struct ExplanationBottomKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

private struct ExplanationExcludedKey: PreferenceKey {
    static var defaultValue: [CGRect] = []
    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value.append(contentsOf: nextValue())
    }
}
