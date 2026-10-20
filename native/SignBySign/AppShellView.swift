import SwiftUI
import SignBySignCore
import SignBySignDesignSystem

struct AppShellView: View {
    let theme: SignTheme
    @State private var navigation = ShellNavigation()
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
        VStack(alignment: .leading, spacing: 12) {
            if navigation.selectedTab == .learn {
                HStack(spacing: 9) {
                    Text("가")
                        .font(SignType.label)
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(LinearGradient(colors: [theme.primaryStart.color, theme.primaryEnd.color],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                                    in: RoundedRectangle(cornerRadius: 10))
                    Text("brand.title")
                        .font(SignType.label)
                        .accessibilityIdentifier("brand.title")
                }
                .padding(.bottom, 14)
                Text("home.headline")
                    .font(SignType.title)
                    .fixedSize(horizontal: false, vertical: true)
                Text("home.subtitle")
                    .font(SignType.body)
                    .foregroundStyle(theme.muted.color)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(title(for: navigation.currentScreen))
                    .font(SignType.title)
                    .accessibilityIdentifier("shell.screenTitle")
            }
            Spacer()
        }
        .padding(.horizontal, SignMetrics.horizontalInset)
        .padding(.top, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var immersivePage: some View {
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
            Spacer()
        }
        .padding(.horizontal, SignMetrics.horizontalInset)
        .padding(.top, 15)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
