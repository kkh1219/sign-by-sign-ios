import SwiftUI
import SignBySignCore
import SignBySignDesignSystem

struct HomeView: View {
    @Environment(\.locale) private var locale
    let theme: SignTheme
    let heroPhotoURL: URL?
    let loadOverview: LoadHomeOverview
    let selectScope: SelectHomeScope
    let changeSettings: ChangeAppSettings
    let onSettingsChanged: (AppPreferences) -> Void
    let onPractice: () -> Void
    let onReview: () -> Void
    let onResume: (StudySession) -> Void

    @State private var overview: HomeOverview?
    @State private var errorKey: String?
    @State private var reloadVersion = 0
    @State private var isSaving = false

    var body: some View {
        VStack(spacing: 0) {
            brand
                .padding(.horizontal, SignMetrics.horizontalInset)
                .padding(.top, 20)
                .padding(.bottom, 12)
                .background(theme.background.color)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            ScrollView {
                VStack(alignment: .leading, spacing: 19) {
                    Text("home.headline")
                        .font(SignType.title)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("home.headline")
                    Text("home.subtitle")
                        .font(SignType.body)
                        .foregroundStyle(theme.muted.color)

                    if let overview {
                        hero(overview)
                        progress(overview)
                        if let session = overview.activeSession {
                            Button { onResume(session) } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("home.continueSession").font(SignType.label)
                                        Text(AppLocalization.position(session.index + 1,
                                                                      total: session.cardIDs.count,
                                                                      key: "study.signPosition", locale: locale))
                                            .font(SignType.caption)
                                            .foregroundStyle(theme.muted.color)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                }
                                .padding(16)
                                .background(theme.surface.color, in: RoundedRectangle(cornerRadius: 18))
                            }
                            .accessibilityIdentifier("home.resume")
                        }
                        focusSection(overview)
                        if overview.reviewCount > 0 { reviewEntry(overview.reviewCount) }
                    } else if errorKey == nil {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, 30)
                    }

                    if let errorKey {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(LocalizedStringKey(errorKey))
                                .foregroundStyle(theme.reviewIcon.color)
                                .accessibilityIdentifier("home.error")
                            SignSecondaryButton("common.retry", theme: theme) { reloadVersion += 1 }
                        }
                    }
                }
                .padding(.horizontal, SignMetrics.horizontalInset)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .accessibilityIdentifier("home.scroll")
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let overview, overview.selectedCount > 0 {
                VStack(spacing: 8) {
                    SignPrimaryButton(overview.activeSession == nil ? "home.practice" : "home.continueSession",
                                      theme: theme) {
                        if let session = overview.activeSession { onResume(session) }
                        else { onPractice() }
                    }
                    .accessibilityIdentifier("home.practice")
                    .disabled(isSaving)
                    if overview.activeSession != nil {
                        Button("home.chooseNewPractice", action: onPractice)
                            .font(SignType.caption)
                            .foregroundStyle(theme.secondaryText.color)
                            .disabled(isSaving)
                            .accessibilityIdentifier("home.chooseNewPractice")
                    }
                }
                .padding(.horizontal, SignMetrics.horizontalInset)
                .padding(.top, 10)
                .padding(.bottom, 8)
                .background(theme.background.color)
            }
        }
        .task(id: "\(reloadVersion)-\(locale.identifier)") { await reload() }
    }

    private var brand: some View {
        HStack(spacing: 9) {
            Text("가")
                .font(SignType.label)
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(LinearGradient(colors: [theme.primaryStart.color, theme.primaryEnd.color],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 10))
            Text("brand.title").font(SignType.label).accessibilityIdentifier("brand.title")
            Spacer()
            Button(action: toggleAppearance) {
                Label(theme.appearance == .dark ? "home.day" : "home.night",
                      systemImage: theme.appearance == .dark ? "sun.max" : "moon.stars")
                    .font(SignType.caption)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(theme.secondaryFill.color, in: Capsule())
            }
            .buttonStyle(SignPressStyle())
            .disabled(isSaving)
            .accessibilityIdentifier("home.themeToggle")
        }
    }

    private func hero(_ overview: HomeOverview) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 10) {
                Text("home.heroLabel")
                    .font(SignType.caption)
                    .textCase(.uppercase)
                Text("home.heroTitle")
                    .font(SignType.heading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(signCount(overview.selectedCount))
                    .font(SignType.caption)
            }
            .foregroundStyle(theme.primaryText.color)
            Spacer(minLength: 0)
            if let heroPhotoURL, let image = UIImage(contentsOfFile: heroPhotoURL.path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 106, height: 106)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 15))
                    .rotationEffect(.degrees(-8))
                    .accessibilityHidden(true)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 176, alignment: .leading)
        .background(LinearGradient(colors: [theme.primaryStart.color, theme.primaryEnd.color],
                                   startPoint: .leading, endPoint: .trailing),
                    in: RoundedRectangle(cornerRadius: 24))
        .accessibilityIdentifier("home.hero")
    }

    private func progress(_ overview: HomeOverview) -> some View {
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(overview.seenCount)/\(overview.totalCount)")
                    .font(SignType.heading)
                    .foregroundStyle(theme.progressStart.color)
                    .accessibilityIdentifier("home.progressCount")
                Text("home.explored")
                    .font(SignType.caption)
                Spacer()
                if overview.reviewCount > 0 {
                    Text(reviewCount(overview.reviewCount))
                        .font(SignType.caption)
                        .foregroundStyle(theme.secondaryText.color)
                }
            }
            SignProgressBar(progress: overview.totalCount == 0 ? 0 :
                            Double(overview.seenCount) / Double(overview.totalCount), theme: theme)
        }
        .padding(.bottom, 12)
        .overlay(alignment: .bottom) { theme.cardBorder.color.frame(height: 1) }
    }

    private func focusSection(_ overview: HomeOverview) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("home.chooseFocus").font(SignType.label)
                Spacer()
                Text(signCount(overview.selectedCount))
                    .font(SignType.caption)
                    .foregroundStyle(theme.muted.color)
                    .accessibilityIdentifier("home.selectedCount")
            }
            HStack(spacing: 8) {
                ForEach(TravelFocus.allCases, id: \.self) { focus in
                    focusButton(focus, overview: overview)
                }
            }
            Text(focusDescription(overview.selectedFocus))
                .font(SignType.caption)
                .foregroundStyle(theme.muted.color)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    categoryButton(nil, overview: overview)
                    ForEach(overview.visibleCategories, id: \.self) { category in
                        categoryButton(category, overview: overview)
                    }
                }
                .padding(.vertical, 2)
            }
            .accessibilityIdentifier("home.categoryStrip")
        }
    }

    private func focusButton(_ focus: TravelFocus, overview: HomeOverview) -> some View {
        let selected = overview.selectedFocus == focus
        return Button { changeScope { try await selectScope.selectFocus(focus) } } label: {
            VStack(spacing: 5) {
                Text(focusSymbol(focus)).font(.title3)
                Text(focusTitle(focus)).font(SignType.caption).lineLimit(2)
                Text(signCount(overview.count(for: focus)))
                    .font(.system(.caption2, design: .rounded))
            }
            .foregroundStyle(selected ? theme.selectedText.color : theme.ink.color)
            .frame(maxWidth: .infinity, minHeight: 86)
            .padding(.horizontal, 3)
            .background(selected ? theme.selectedFill.color : theme.surface.color,
                        in: RoundedRectangle(cornerRadius: 17))
            .overlay(RoundedRectangle(cornerRadius: 17)
                .strokeBorder(selected ? theme.selectedBorder.color : theme.cardBorder.color))
        }
        .disabled(isSaving)
        .accessibilityIdentifier("home.focus.\(focus.rawValue)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func categoryButton(_ category: SignCategory?, overview: HomeOverview) -> some View {
        let selected = overview.selectedCategory == category
        return Button { changeScope { try await selectScope.selectCategory(category) } } label: {
            HStack(spacing: 5) {
                Text(category.map(categorySymbol) ?? "✦")
                Text(category.map(categoryTitle) ?? LocalizedStringKey("home.allInFocus"))
                if let category {
                    Text("\(overview.categoryCount(category))")
                        .foregroundStyle(theme.muted.color)
                }
            }
            .font(SignType.caption)
            .foregroundStyle(selected ? theme.selectedText.color : theme.ink.color)
            .padding(.horizontal, 13)
            .frame(minHeight: SignMetrics.minimumTapTarget)
            .background(selected ? theme.selectedFill.color : theme.surface.color, in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? theme.selectedBorder.color : theme.cardBorder.color))
        }
        .disabled(isSaving)
        .accessibilityIdentifier("home.category.\(category?.rawValue ?? "all")")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func reviewEntry(_ count: Int) -> some View {
        Button(action: onReview) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("home.reviewSaved").font(SignType.label)
                    Text(reviewCount(count)).font(SignType.caption).foregroundStyle(theme.muted.color)
                }
                Spacer()
                Image(systemName: "chevron.right")
            }
            .foregroundStyle(theme.ink.color)
            .padding(16)
            .background(theme.surface.color, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(theme.cardBorder.color))
        }
        .accessibilityIdentifier("home.reviewEntry")
    }

    private func changeScope(_ action: @escaping () async throws -> Void) {
        guard !isSaving else { return }
        isSaving = true
        errorKey = nil
        Task {
            defer { isSaving = false }
            do {
                try await action()
            } catch {
                errorKey = "home.error.save"
                return
            }
            do {
                overview = try await loadOverview.execute()
            } catch {
                overview = nil
                errorKey = "home.error.load"
            }
        }
    }

    private func toggleAppearance() {
        guard !isSaving else { return }
        isSaving = true
        errorKey = nil
        Task { @MainActor in
            defer { isSaving = false }
            do {
                let next: Appearance = theme.appearance == .dark ? .light : .dark
                onSettingsChanged(try await changeSettings.setAppearance(next))
            } catch { errorKey = "home.error.save" }
        }
    }

    private func reload() async {
        do {
            overview = try await loadOverview.execute()
            errorKey = nil
        } catch {
            overview = nil
            errorKey = "home.error.load"
        }
    }

    private func signCount(_ count: Int) -> String {
        AppLocalization.count(count, key: count == 1 ? "home.signCount.one" : "home.signsCount",
                              locale: locale)
    }

    private func reviewCount(_ count: Int) -> String {
        AppLocalization.count(count, key: "home.reviewCount", locale: locale)
    }

    private func focusTitle(_ focus: TravelFocus) -> LocalizedStringKey {
        switch focus {
        case .mustKnow: "focus.mustKnow"
        case .exploreMore: "focus.exploreMore"
        case .allSigns: "focus.allSigns"
        }
    }

    private func focusDescription(_ focus: TravelFocus) -> LocalizedStringKey {
        switch focus {
        case .mustKnow: "home.focus.mustKnowDescription"
        case .exploreMore: "home.focus.exploreDescription"
        case .allSigns: "home.focus.allDescription"
        }
    }

    private func focusSymbol(_ focus: TravelFocus) -> String {
        switch focus {
        case .mustKnow: "✦"
        case .exploreMore: "♡"
        case .allSigns: "▦"
        }
    }

    private func categoryTitle(_ category: SignCategory) -> LocalizedStringKey {
        switch category {
        case .transport: "category.transport"
        case .restrooms: "category.restrooms"
        case .safety: "category.safety"
        case .health: "category.health"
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
        case .health: "💊"
        case .restaurants: "🍽️"
        case .cafes: "☕"
        case .shopping: "🛍️"
        case .sights: "🏯"
        case .stay: "🛏️"
        }
    }
}
