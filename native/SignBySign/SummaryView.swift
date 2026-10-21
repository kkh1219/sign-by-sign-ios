import SwiftUI
import SignBySignCore
import SignBySignDesignSystem

struct SummaryView: View {
    @Environment(\.locale) private var locale
    let theme: SignTheme
    let loadOverview: LoadCompletionOverview
    let onHome: () -> Void
    let onReview: () -> Void

    @State private var overview: CompletionOverview?
    @State private var failed = false
    @State private var reloadID = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onHome) {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                        .background(theme.secondaryFill.color, in: Circle())
                }
                .accessibilityLabel(Text("common.close"))
                .accessibilityIdentifier("shell.dismiss")
                Spacer()
            }
            .padding(.horizontal, SignMetrics.horizontalInset)
            .padding(.top, 12)

            if let overview {
                ScrollView {
                    VStack(spacing: 20) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 62))
                            .foregroundStyle(theme.progressStart.color)
                            .padding(.top, 22)
                        Text("summary.wellDone")
                            .font(SignType.caption)
                            .foregroundStyle(theme.progressStart.color)
                        Text("shell.summary")
                            .font(SignType.title)
                            .accessibilityIdentifier("summary.title")
                        Text(AppLocalization.count(overview.summary.completed,
                                                   key: "summary.completedCount", locale: locale))
                            .font(SignType.body)
                            .foregroundStyle(theme.muted.color)
                        HStack(spacing: 10) {
                            stat(overview.summary.known, title: "summary.knew", icon: "heart.fill")
                            stat(overview.summary.unknown, title: "summary.toReview", icon: "arrow.clockwise")
                        }
                        .padding(.top, 8)
                        VStack(alignment: .leading, spacing: 12) {
                            Text("summary.revisit")
                                .font(SignType.heading)
                            if overview.previewCards.isEmpty {
                                Text(overview.summary.unknown == 0
                                     ? "summary.noReview" : "summary.previewUnavailable")
                                    .font(SignType.body)
                                    .foregroundStyle(theme.muted.color)
                            } else {
                                FlowPreview(cards: overview.previewCards, theme: theme)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 6)
                    }
                    .padding(.horizontal, SignMetrics.horizontalInset)
                }
                VStack(spacing: 8) {
                    SignPrimaryButton(overview.summary.unknown > 0
                                      ? "summary.reviewSaved" : "summary.backHome",
                                      theme: theme,
                                      action: overview.summary.unknown > 0 ? onReview : onHome)
                        .accessibilityIdentifier("summary.primary")
                    if overview.summary.unknown > 0 {
                        SignSecondaryButton("summary.backHome", theme: theme, action: onHome)
                            .accessibilityIdentifier("summary.home")
                    }
                }
                .padding(.horizontal, SignMetrics.horizontalInset)
                .padding(.bottom, 12)
            } else if failed {
                VStack(spacing: 12) {
                    Text("summary.loadError")
                    SignSecondaryButton("common.retry", theme: theme) { reloadID += 1 }
                    SignSecondaryButton("summary.backHome", theme: theme, action: onHome)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: reloadID) {
            failed = false
            do {
                overview = try await loadOverview.execute()
                if overview == nil { failed = true }
            } catch { failed = true }
        }
    }

    private func stat(_ count: Int, title: LocalizedStringKey, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Image(systemName: icon).font(.title3)
            Text("\(count)").font(SignType.title)
            Text(title).font(SignType.caption)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(17)
        .background(theme.surface.color, in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct FlowPreview: View {
    let cards: [SignCard]
    let theme: SignTheme

    var body: some View {
        // A compact vertical stack stays legible at accessibility text sizes.
        VStack(alignment: .leading, spacing: 8) {
            ForEach(cards) { card in
                Text(card.korean)
                    .koreanSpeech(card.korean)
                    .font(SignType.label)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(theme.surface.color, in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .accessibilityIdentifier("summary.preview")
    }
}
