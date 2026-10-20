import SwiftUI
import SignBySignDesignSystem

struct OnboardingView: View {
    let theme: SignTheme
    let photoURL: URL?
    let isStarting: Bool
    let errorKey: String?
    let onStart: () -> Void

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    photo
                        .frame(height: min(max(geometry.size.height * 0.38, 190), 310))
                        .frame(maxWidth: .infinity)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 28))
                        .padding(.bottom, 23)

                    Text("onboarding.eyebrow")
                        .font(SignType.caption)
                        .foregroundStyle(theme.selectedText.color)
                        .padding(.bottom, 8)

                    Text("onboarding.title")
                        .font(SignType.title)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("onboarding.title")
                        .padding(.bottom, 10)

                    Text("onboarding.body")
                        .font(SignType.body)
                        .foregroundStyle(theme.muted.color)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 10) {
                        legend("onboarding.unknown", symbol: "arrow.left", fill: theme.reviewFill.color,
                               foreground: theme.reviewIcon.color)
                        legend("onboarding.known", symbol: "arrow.right", fill: theme.selectedFill.color,
                               foreground: theme.selectedText.color)
                    }
                    .padding(.top, 22)
                    .accessibilityIdentifier("onboarding.legend")
                }
                .padding(.horizontal, SignMetrics.horizontalInset)
                .padding(.top, 12)
                .padding(.bottom, 20)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 9) {
                if let errorKey {
                    Text(LocalizedStringKey(errorKey))
                        .font(SignType.caption)
                        .foregroundStyle(theme.reviewIcon.color)
                        .accessibilityIdentifier("onboarding.error")
                }
                SignPrimaryButton("onboarding.start", theme: theme, action: onStart)
                    .disabled(isStarting)
                    .accessibilityIdentifier("onboarding.start")
                Text("onboarding.note")
                    .font(SignType.caption)
                    .foregroundStyle(theme.muted.color)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, SignMetrics.horizontalInset)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity)
            .background(theme.background.color)
        }
        .foregroundStyle(theme.ink.color)
        .background(SignScreenBackground(theme: theme))
    }

    @ViewBuilder private var photo: some View {
        if let photoURL, let image = UIImage(contentsOfFile: photoURL.path) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .accessibilityLabel(Text("onboarding.photoDescription"))
        } else {
            Rectangle()
                .fill(theme.selectedFill.color)
                .overlay(Image(systemName: "signpost.right.fill")
                    .font(.largeTitle).foregroundStyle(theme.selectedText.color))
                .accessibilityHidden(true)
        }
    }

    private func legend(_ key: LocalizedStringKey, symbol: String,
                        fill: Color, foreground: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
            Text(key).fixedSize(horizontal: false, vertical: true)
        }
        .font(SignType.caption)
        .foregroundStyle(foreground)
        .frame(maxWidth: .infinity, minHeight: 50)
        .padding(.horizontal, 6)
        .background(fill, in: RoundedRectangle(cornerRadius: 14))
    }
}
