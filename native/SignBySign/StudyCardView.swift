import SwiftUI
import SignBySignCore
import SignBySignDesignSystem

struct StudyCardView: View {
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let theme: SignTheme
    let session: StudySession
    let loadDeck: LoadStudyDeck
    let photoURL: (PhotoReference) -> URL?
    let onClose: () -> Void
    let onListen: (SignCard) throws -> Void
    let onZoom: (SignCard) -> Void
    let onAnswer: (CardSwipeDecision) async throws -> AnswerStudyCardOutcome
    let onAnswered: (AnswerStudyCardOutcome) -> Void

    @State private var deck: StudyDeck?
    @State private var loadFailed = false
    @State private var dragX: CGFloat = 0
    @State private var dragY: CGFloat = 0
    @State private var isAnswering = false
    @State private var audioFailed = false
    @State private var saveFailed = false
    private let swipePolicy = CardSwipePolicy()

    var body: some View {
        VStack(spacing: 0) {
            header
            if let deck {
                metadata(deck)
                cardStage(deck)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Text("study.cardHint")
                    .font(SignType.caption)
                    .foregroundStyle(theme.muted.color)
                    .padding(.vertical, 10)
                if audioFailed {
                    Text("study.audioError")
                        .font(SignType.caption)
                        .foregroundStyle(theme.reviewIcon.color)
                        .accessibilityIdentifier("study.audioError")
                }
                if saveFailed {
                    Text("study.saveError")
                        .font(SignType.caption)
                        .foregroundStyle(theme.reviewIcon.color)
                        .accessibilityIdentifier("study.saveError")
                }
                controls(deck)
            } else if loadFailed {
                VStack(spacing: 12) {
                    Text("study.loadError")
                        .accessibilityIdentifier("study.loadError")
                    SignSecondaryButton("common.retry", theme: theme) { Task { await reload() } }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(.horizontal, SignMetrics.horizontalInset)
        .padding(.top, 12)
        .task(id: "\(session.id)-\(session.index)-\(locale.identifier)") { await reload() }
    }

    private var header: some View {
        VStack(spacing: 10) {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                        .background(theme.secondaryFill.color, in: Circle())
                }
                .accessibilityLabel(Text("common.close"))
                .accessibilityIdentifier("shell.dismiss")
                .disabled(isAnswering)
                Spacer()
                Text(AppLocalization.position(session.index + 1, total: session.cardIDs.count,
                                              key: "study.signPosition", locale: locale))
                    .font(SignType.label)
                    .accessibilityIdentifier("session.currentProgress")
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            SignProgressBar(progress: Double(session.index) / Double(session.cardIDs.count), theme: theme)
                .accessibilityLabel(Text("study.progressLabel"))
                .accessibilityIdentifier("study.progressBar")
        }
    }

    private func metadata(_ deck: StudyDeck) -> some View {
        VStack(spacing: 8) {
            HStack {
                Text(groupTitle(deck.current.category.group))
                    .font(SignType.label)
                Spacer()
                Text(AppLocalization.position(deck.position, total: deck.total,
                                              key: "study.progressCompact", locale: locale))
                    .font(SignType.caption)
                    .foregroundStyle(theme.selectedText.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityLabel(Text(AppLocalization.position(
                        deck.position, total: deck.total, key: "study.signPosition", locale: locale)))
                    .accessibilityIdentifier("study.progressCompact")
            }
            VStack(alignment: .leading, spacing: 5) {
                if let place = deck.current.place(for: deck.language) {
                    Label(place, systemImage: "mappin.circle.fill")
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 8) {
                    Text(categorySymbol(deck.current.category))
                    Text(categoryTitle(deck.current.category))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .font(SignType.caption)
            .foregroundStyle(theme.ink.color)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.surface.color, in: Capsule())
        }
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    private func cardStage(_ deck: StudyDeck) -> some View {
        GeometryReader { geometry in
            let cardHeight = max(180, geometry.size.height - 22)
            ZStack {
                ForEach(Array(deck.next.enumerated()).reversed(), id: \.offset) { depth, card in
                    photo(card, current: false)
                        .frame(height: cardHeight)
                        .scaleEffect(1 - CGFloat(depth + 1) * 0.035)
                        .offset(y: CGFloat(depth + 1) * 11)
                        .accessibilityHidden(true)
                }
                photo(deck.current, current: true)
                    .frame(height: cardHeight)
                    .overlay(alignment: .top) {
                        if let preview = swipePolicy.preview(horizontal: Double(dragX), vertical: Double(dragY)) {
                            Text(preview == .review ? "study.review" : "study.known")
                                .font(SignType.heading)
                                .padding(12)
                                .foregroundStyle(.white)
                                .background(preview == .review ? theme.reviewIcon.color : theme.knownFill.color,
                                            in: Capsule())
                                .padding(.top, 20)
                                .accessibilityIdentifier("study.swipePreview")
                        }
                    }
                    .offset(x: dragX, y: dragY * 0.15)
                    .rotationEffect(.degrees(SignMotionPolicy(reduceMotion: reduceMotion)
                        .cardRotationDegrees(horizontal: Double(dragX))))
                    .contentShape(Rectangle())
                    .onTapGesture { if !isAnswering { onZoom(deck.current) } }
                    .gesture(
                        DragGesture(minimumDistance: 8)
                            .onChanged { value in
                                guard !isAnswering else { return }
                                dragX = value.translation.width
                                dragY = value.translation.height
                            }
                            .onEnded { value in
                                let decision = swipePolicy.decision(
                                    horizontal: Double(value.translation.width),
                                    vertical: Double(value.translation.height)
                                )
                                if let decision { submit(decision) }
                                else { resetDrag() }
                            }
                    )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityIdentifier("study.cardStage")
    }

    private func photo(_ card: SignCard, current: Bool) -> some View {
        ZStack {
            theme.overlay.color
            if let url = photoURL(card.photo), let image = StudyPhotoCache.image(at: url) {
                GeometryReader { geometry in
                    let focus = card.photoFocus
                    let scale = focus?.scale ?? 1
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .scaleEffect(scale)
                        .offset(x: (0.5 - (focus?.x ?? 0.5)) * scale * geometry.size.width,
                                y: (0.5 - (focus?.y ?? 0.5)) * scale * geometry.size.height)
                }
                .accessibilityLabel(Text("study.signPhoto"))
                .accessibilityIdentifier(current ? "study.photo.current" : "study.photo.next")
            } else {
                Text("study.photoUnavailable")
                    .font(SignType.label)
                    .foregroundStyle(.white)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: SignMetrics.cardCornerRadius))
        .overlay(RoundedRectangle(cornerRadius: SignMetrics.cardCornerRadius)
            .strokeBorder(theme.cardBorder.color, lineWidth: 2))
        .shadow(color: theme.overlay.color.opacity(0.24), radius: 16, y: 8)
        .accessibilityElement(children: .contain)
    }

    private func controls(_ deck: StudyDeck) -> some View {
        HStack(spacing: 0) {
            action(.review, "study.review") { submit(.review) }
            Spacer(minLength: 2)
            action(.audio, "study.listen") {
                do { try onListen(deck.current); audioFailed = false }
                catch { audioFailed = true }
            }
            Spacer(minLength: 2)
            action(.known, "study.known") { submit(.known) }
        }
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    private func action(_ kind: SignRoundActionKind, _ title: LocalizedStringKey,
                        action: @escaping () -> Void) -> some View {
        SignRoundActionButton(kind: kind, title: title, theme: theme,
                              wide: kind == .audio, action: action)
            .disabled(isAnswering)
            .accessibilityIdentifier(actionIdentifier(kind))
    }

    private func actionIdentifier(_ kind: SignRoundActionKind) -> String {
        switch kind {
        case .review: "study.action.review"
        case .audio: "study.action.listen"
        case .zoom: "study.action.zoom"
        case .known: "study.action.known"
        }
    }

    private func submit(_ decision: CardSwipeDecision) {
        guard !isAnswering else { return }
        isAnswering = true
        saveFailed = false
        Task { @MainActor in
            do {
                let outcome = try await onAnswer(decision)
                let motion = SignMotionPolicy(reduceMotion: reduceMotion)
                if motion.cardExitDuration > 0 {
                    withAnimation(.easeOut(duration: motion.cardExitDuration)) {
                        dragX = decision == .review ? -650 : 650
                        dragY = 0
                    }
                    try? await Task.sleep(for: .seconds(motion.cardExitDelay))
                }
                dragX = 0
                dragY = 0
                isAnswering = false
                onAnswered(outcome)
            } catch {
                saveFailed = true
                resetDrag()
                isAnswering = false
            }
        }
    }

    private func resetDrag() {
        if reduceMotion {
            dragX = 0
            dragY = 0
        } else {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                dragX = 0
                dragY = 0
            }
        }
    }

    private func reload() async {
        deck = nil
        loadFailed = false
        audioFailed = false
        do {
            let loaded = try await loadDeck.execute(session: session)
            guard !Task.isCancelled else { return }
            deck = loaded
        } catch {
            guard !Task.isCancelled else { return }
            loadFailed = true
        }
    }

    private func groupTitle(_ focus: TravelFocus) -> LocalizedStringKey {
        focus == .mustKnow ? "focus.mustKnow" : "focus.exploreMore"
    }

    private func categoryTitle(_ category: SignCategory) -> LocalizedStringKey {
        switch category {
        case .transport: "category.transport"
        case .restrooms: "category.restrooms"
        case .safety: "category.safety"
        case .medical: "category.medical"
        case .amenities: "category.amenities"
        case .restaurants: "category.restaurants"
        case .cafes: "category.cafes"
        case .shopping: "category.shopping"
        case .sights: "category.sights"
        case .stay: "category.stay"
        }
    }

    private func categorySymbol(_ category: SignCategory) -> String {
        switch category {
        case .transport: "🚇"
        case .restrooms: "🚻"
        case .safety: "🚭"
        case .medical: "🏥"
        case .amenities: "🧳"
        case .restaurants: "🍽️"
        case .cafes: "☕"
        case .shopping: "🛍️"
        case .sights: "🏯"
        case .stay: "🛏️"
        }
    }
}

enum StudyPhotoCache {
    static let images: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 32 * 1_024 * 1_024
        return cache
    }()

    static func image(at url: URL) -> UIImage? {
        let key = url.path as NSString
        if let cached = images.object(forKey: key) { return cached }
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        let pixels = image.size.width * image.scale * image.size.height * image.scale
        images.setObject(image, forKey: key, cost: Int(pixels * 4))
        return image
    }
}
