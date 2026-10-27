import SwiftUI
import SignBySignCore
import SignBySignDesignSystem

struct ReviewView: View {
    @Environment(\.locale) private var locale
    let theme: SignTheme
    let loadOverview: LoadReviewOverview
    let photoURL: (PhotoReference) -> URL?
    let onDetail: (CardID) -> Void
    let onPractice: () -> Void
    let onLearn: () -> Void

    @State private var overview: ReviewOverview?
    @State private var failed = false
    @State private var reloadID = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("tab.review")
                .font(SignType.title)
                .padding(.horizontal, SignMetrics.horizontalInset)
                .padding(.top, 22)
            if let overview {
                if overview.items.isEmpty {
                    VStack(spacing: 15) {
                        Image(systemName: "heart.text.square")
                            .font(.system(size: 52))
                            .foregroundStyle(theme.progressStart.color)
                        Text("review.emptyTitle").font(SignType.heading)
                        Text("review.emptyBody")
                            .font(SignType.body)
                            .foregroundStyle(theme.muted.color)
                            .multilineTextAlignment(.center)
                        SignPrimaryButton("review.learnSigns", theme: theme, action: onLearn)
                            .accessibilityIdentifier("review.learn")
                    }
                    .padding(.horizontal, SignMetrics.horizontalInset)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Text(AppLocalization.count(overview.items.count, key: "review.savedCount",
                                               locale: locale))
                        .font(SignType.body)
                        .foregroundStyle(theme.muted.color)
                        .padding(.horizontal, SignMetrics.horizontalInset)
                        .padding(.top, 7)
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(overview.items, id: \.card.id) { item in
                                row(item)
                            }
                        }
                        .padding(.horizontal, SignMetrics.horizontalInset)
                        .padding(.vertical, 16)
                    }
                    SignPrimaryButton("sessionSetup.reviewAction", theme: theme, action: onPractice)
                        .accessibilityIdentifier("review.practice")
                        .padding(.horizontal, SignMetrics.horizontalInset)
                        .padding(.bottom, 10)
                }
            } else if failed {
                VStack(spacing: 12) {
                    Text("review.loadError")
                    SignSecondaryButton("common.retry", theme: theme) { reloadID += 1 }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: "\(reloadID)-\(locale.identifier)") { await reload() }
    }

    private func row(_ item: ReviewItem) -> some View {
        Button { onDetail(item.card.id) } label: {
            HStack(spacing: 13) {
                ZStack {
                    theme.overlay.color
                    if let url = photoURL(item.card.photo), let image = StudyPhotoCache.image(at: url) {
                        Image(uiImage: image).resizable().scaledToFill()
                    }
                }
                .frame(width: 62, height: 62)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.card.korean).font(SignType.label)
                        .koreanSpeech(item.card.korean)
                    let displayMeaning = item.meaning.flatMap {
                        $0.status == .missing ? nil : $0.meaning
                    }
                    Text(displayMeaning ?? AppLocalization.string("review.missingMeaning", locale: locale))
                        .font(SignType.caption)
                        .foregroundStyle(theme.muted.color)
                        .lineLimit(2)
                    HStack(spacing: 4) {
                        Text(categorySymbol(item.card.category))
                        Text(categoryTitle(item.card.category))
                    }
                    .font(SignType.caption)
                    .foregroundStyle(theme.progressStart.color)
                    if let place = item.place {
                        Text(place).font(SignType.caption).foregroundStyle(theme.muted.color)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .foregroundStyle(theme.muted.color)
            }
            .padding(9)
            .background(theme.surface.color, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(SignPressStyle())
        .accessibilityIdentifier("review.card.\(item.card.id)")
    }

    private func reload() async {
        failed = false
        do { overview = try await loadOverview.execute() }
        catch { failed = true }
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
