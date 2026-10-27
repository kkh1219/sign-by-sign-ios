import SwiftUI
import SignBySignCore
import SignBySignDesignSystem

struct HomeView: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let theme: SignTheme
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
                VStack(alignment: .leading, spacing: 16) {
                    if let overview {
                        introduction
                        focusSection(overview)
                        categorySection(overview)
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
                .padding(.top, 16)
                .padding(.bottom, 24)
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
            Image("BrandMark")
                .resizable()
                .scaledToFit()
                .frame(width: 36, height: 36)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .accessibilityHidden(true)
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

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("home.dashboardTitle")
                .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                .foregroundStyle(theme.ink.color)
                .accessibilityIdentifier("home.dashboardTitle")
            Text("home.dashboardSubtitle")
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(theme.muted.color)
        }
        .padding(.bottom, 2)
    }

    private func progress(_ overview: HomeOverview) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.system(size: 25, weight: .medium))
                    .foregroundStyle(theme.secondaryText.color)
                    .frame(width: 48, height: 48)
                    .background(theme.selectedFill.color, in: RoundedRectangle(cornerRadius: 15))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(overview.seenCount)/\(overview.totalCount)")
                            .font(.system(.title3, design: .rounded, weight: .bold))
                            .foregroundStyle(theme.ink.color)
                            .accessibilityIdentifier("home.progressCount")
                        Text("home.explored")
                            .font(SignType.caption)
                            .foregroundStyle(theme.muted.color)
                    }
                    SignProgressBar(progress: overview.totalCount == 0 ? 0 :
                                    Double(overview.seenCount) / Double(overview.totalCount), theme: theme)
                }
            }
            .padding(12)
            .background(theme.modal.color, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(theme.cardBorder.color))
        }
    }

    private func focusSection(_ overview: HomeOverview) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    Text("home.chooseFocus").font(SignType.heading)
                    selectedCount(overview)
                }
                VStack(spacing: 8) {
                    ForEach(TravelFocus.allCases, id: \.self) { focus in
                        focusButton(focus, overview: overview)
                    }
                }
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Text("home.chooseFocus")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                    Spacer()
                    selectedCount(overview)
                }
                HStack(spacing: 8) {
                    ForEach(TravelFocus.allCases, id: \.self) { focus in
                        focusButton(focus, overview: overview)
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.modal.color, in: RoundedRectangle(cornerRadius: 25))
        .overlay(RoundedRectangle(cornerRadius: 25).strokeBorder(theme.cardBorder.color))
    }

    private func categorySection(_ overview: HomeOverview) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("home.chooseCategory")
                    .font(.system(.title2, design: .rounded, weight: .bold))
                Spacer()
                allCategoriesButton(overview)
            }
            LazyVGrid(columns: dynamicTypeSize.isAccessibilitySize
                      ? [GridItem(.flexible())]
                      : [GridItem(.flexible(), spacing: 10), GridItem(.flexible())],
                      alignment: .leading, spacing: 10) {
                ForEach(overview.visibleCategories, id: \.self) { category in
                    categoryButton(category, overview: overview)
                }
            }
            .accessibilityIdentifier("home.categoryGrid")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.secondaryFill.color, in: RoundedRectangle(cornerRadius: 25))
    }

    private func allCategoriesButton(_ overview: HomeOverview) -> some View {
        let selected = overview.selectedCategory == nil
        return Button { changeScope { try await selectScope.selectCategory(nil) } } label: {
            Text("home.allCategories")
                .font(SignType.caption)
                .foregroundStyle(selected ? theme.selectedText.color : theme.ink.color)
                .padding(.horizontal, 12)
                .frame(minHeight: 36)
                .background(selected ? theme.selectedFill.color : theme.modal.color, in: Capsule())
                .overlay(Capsule().strokeBorder(selected ? theme.selectedBorder.color : theme.cardBorder.color))
        }
        .disabled(isSaving)
        .accessibilityIdentifier("home.category.all")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func selectedCount(_ overview: HomeOverview) -> some View {
        Text(signCount(overview.selectedCount))
            .font(SignType.caption)
            .foregroundStyle(theme.muted.color)
            .accessibilityIdentifier("home.selectedCount")
    }

    private func focusButton(_ focus: TravelFocus, overview: HomeOverview) -> some View {
        let selected = overview.selectedFocus == focus
        return Button { changeScope { try await selectScope.selectFocus(focus) } } label: {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    HStack(spacing: 12) {
                        Text(focusSymbol(focus)).font(.title3)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(focusTitle(focus)).font(SignType.label)
                            Text(signCount(overview.count(for: focus))).font(SignType.caption)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                } else {
                    VStack(spacing: 6) {
                        Text(focusSymbol(focus))
                            .font(.system(size: 29, weight: .semibold))
                            .frame(height: 34)
                        Text(focusTitle(focus))
                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                            .lineLimit(2)
                        Text(signCount(overview.count(for: focus)))
                            .font(.system(.caption, design: .rounded))
                    }
                    .padding(.horizontal, 4)
                }
            }
            .foregroundStyle(selected ? theme.selectedText.color : theme.ink.color)
            .frame(maxWidth: .infinity, minHeight: dynamicTypeSize.isAccessibilitySize ? 70 : 98)
            .background(selected ? theme.selectedFill.color : theme.background.color,
                        in: RoundedRectangle(cornerRadius: 19))
            .overlay(RoundedRectangle(cornerRadius: 19)
                .strokeBorder(selected ? theme.selectedBorder.color : theme.cardBorder.color))
        }
        .disabled(isSaving)
        .accessibilityIdentifier("home.focus.\(focus.rawValue)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func categoryButton(_ category: SignCategory, overview: HomeOverview) -> some View {
        let selected = overview.selectedCategory == category
        return Button { changeScope { try await selectScope.selectCategory(category) } } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(categorySymbol(category))
                        .font(.system(size: 23))
                        .frame(width: 36, height: 36)
                        .background(selected ? theme.modal.color : theme.secondaryFill.color,
                                    in: RoundedRectangle(cornerRadius: 11))
                        .accessibilityHidden(true)
                    Spacer(minLength: 0)
                    Text("\(overview.categoryCount(category))")
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .foregroundStyle(selected ? theme.selectedText.color : theme.muted.color)
                }
                Text(categoryTitle(category))
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            .foregroundStyle(selected ? theme.selectedText.color : theme.ink.color)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
            .background(selected ? theme.selectedFill.color : theme.modal.color,
                        in: RoundedRectangle(cornerRadius: 17))
            .overlay(RoundedRectangle(cornerRadius: 17)
                .strokeBorder(selected ? theme.selectedBorder.color : theme.cardBorder.color))
        }
        .disabled(isSaving)
        .accessibilityIdentifier("home.category.\(category.rawValue)")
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
