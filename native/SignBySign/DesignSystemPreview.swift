import SwiftUI
import SignBySignCore
import SignBySignDesignSystem

#if DEBUG
struct DesignSystemPreview: View {
    @ScaledMetric(relativeTo: .caption) private var scaledTabFontSize = 11
    @State private var appearance: Appearance = ProcessInfo.processInfo.arguments.contains("-design-theme-dark") ? .dark : .light
    @State private var selectedChip = true
    @State private var progress = 0.4

    private var theme: SignTheme { SignTheme(appearance: appearance) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text("sign by sign")
                        .font(SignType.heading)
                    Spacer()
                    SignSecondaryButton(appearance == .dark ? "Day" : "Night", theme: theme) {
                        appearance = appearance == .dark ? .light : .dark
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityIdentifier("design.themeToggle")
                }

                Text("Read the city,\none sign at a time.")
                    .font(SignType.title)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("design.title")

                Text("Travel signs, sorted by what you need first.")
                    .font(SignType.body)
                    .foregroundStyle(theme.muted.color)

                SignPhotoCard(theme: theme) {
                    ZStack(alignment: .bottomLeading) {
                        LinearGradient(colors: [theme.primaryStart.color, theme.primaryEnd.color],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                        Image(systemName: "signpost.right.fill")
                            .font(.system(size: 80))
                            .foregroundStyle(theme.primaryText.color.opacity(0.75))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        Text("화장실  ·  Restrooms")
                            .font(SignType.heading)
                            .foregroundStyle(theme.primaryText.color)
                            .padding(20)
                    }
                    .frame(height: 210)
                }
                .accessibilityIdentifier("design.photoCard")

                HStack(spacing: 10) {
                    SignChip("Must know", selected: selectedChip, theme: theme) {
                        selectedChip.toggle()
                    }
                    SignChip("Explore more", selected: !selectedChip, theme: theme) {
                        selectedChip.toggle()
                    }
                }

                SignProgressBar(progress: progress, theme: theme)
                    .accessibilityIdentifier("design.progress")

                HStack(alignment: .top) {
                    SignRoundActionButton(kind: .review, title: "Review", theme: theme) { progress = 0.6 }
                    Spacer(minLength: 0)
                    SignRoundActionButton(kind: .audio, title: "Listen", theme: theme) {}
                    Spacer(minLength: 0)
                    SignRoundActionButton(kind: .zoom, title: "Zoom", theme: theme) {}
                    Spacer(minLength: 0)
                    SignRoundActionButton(kind: .known, title: "I know", theme: theme) { progress = 0.8 }
                }
                .accessibilityIdentifier("design.actionRow")

                SignPrimaryButton("Practice", theme: theme) { progress = 1 }
                    .accessibilityIdentifier("design.primaryButton")
                SignSecondaryButton("Review saved signs", theme: theme) {}

                SignModalSurface(theme: theme) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("A sign worth remembering")
                            .font(SignType.heading)
                        Text("Swipe up for the next sign")
                            .font(SignType.body)
                            .foregroundStyle(theme.muted.color)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityIdentifier("design.modal")
            }
            .padding(.horizontal, SignMetrics.horizontalInset)
            .padding(.top, 18)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                tabItem("Learn", symbol: "house.fill")
                tabItem("Review", symbol: "heart")
            }
            .foregroundStyle(theme.tabInactive.color)
            .padding(.horizontal, SignMetrics.horizontalInset)
            .frame(minHeight: 50)
            .background(theme.tabSurface.color)
            .accessibilityIdentifier("design.tabBar")
        }
        .foregroundStyle(theme.ink.color)
        .background(SignScreenBackground(theme: theme))
        .preferredColorScheme(appearance == .dark ? .dark : .light)
        .accessibilityIdentifier(appearance == .dark ? "design.dark" : "design.light")
    }

    private func tabItem(_ title: String, symbol: String) -> some View {
        VStack(spacing: 2) {
            Image(systemName: symbol)
                .font(.system(size: min(scaledTabFontSize + 5, 22)))
            Text(title)
                .font(.system(size: min(scaledTabFontSize, 16), weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 50)
    }
}

struct DesignSystemPreview_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            DesignSystemPreview()
                .previewDevice("iPhone SE (3rd generation)")
                .previewDisplayName("Peach · small iPhone")
            DesignSystemPreview()
                .environment(\.sizeCategory, .accessibilityExtraExtraExtraLarge)
                .previewDevice("iPhone 16")
                .previewDisplayName("Peach · large text")
        }
    }
}
#else
struct DesignSystemPreview: View {
    var body: some View { EmptyView() }
}
#endif
