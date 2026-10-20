public enum MainTab: String, CaseIterable, Sendable {
    case learn, capture, mySigns, review, settings

    public var screen: AppScreen {
        switch self {
        case .learn: .home
        case .capture: .capture
        case .mySigns: .mySigns
        case .review: .review
        case .settings: .settings
        }
    }
}

public enum ImmersiveRoute: Sendable {
    case countPicker, card, explanation, summary, zoom, analysis

    public var screen: AppScreen {
        switch self {
        case .countPicker: .countPicker
        case .card: .card
        case .explanation: .explanation
        case .summary: .summary
        case .zoom: .zoom
        case .analysis: .analysis
        }
    }
}

public struct ShellNavigation: Sendable {
    public private(set) var selectedTab: MainTab = .learn
    public private(set) var path: [ImmersiveRoute] = []

    public init() {}

    public var currentScreen: AppScreen { path.last?.screen ?? selectedTab.screen }
    public var showsTabBar: Bool { path.isEmpty }

    public mutating func select(_ tab: MainTab) {
        selectedTab = tab
        path.removeAll()
    }

    public mutating func push(_ route: ImmersiveRoute) {
        path.append(route)
    }

    public mutating func back() {
        if !path.isEmpty { path.removeLast() }
    }

    public mutating func closeToLearn() {
        selectedTab = .learn
        path.removeAll()
    }
}
