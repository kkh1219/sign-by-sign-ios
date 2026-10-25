import SwiftUI

public enum SignType {
    public static let title: Font = .system(.largeTitle, design: .rounded, weight: .heavy)
    public static let heading: Font = .system(.title2, design: .rounded, weight: .bold)
    public static let body: Font = .system(.body, design: .rounded)
    public static let label: Font = .system(.subheadline, design: .rounded, weight: .bold)
    public static let caption: Font = .system(.caption, design: .rounded, weight: .semibold)
}

public struct SignScreenBackground: View {
    public let theme: SignTheme

    public init(theme: SignTheme) { self.theme = theme }

    public var body: some View {
        LinearGradient(
            colors: [theme.backgroundTop.color, theme.background.color, theme.backgroundBottom.color],
            startPoint: .top, endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

public struct SignPrimaryButton: View {
    public let title: LocalizedStringKey
    public let theme: SignTheme
    public let action: () -> Void

    public init(_ title: LocalizedStringKey, theme: SignTheme, action: @escaping () -> Void) {
        self.title = title
        self.theme = theme
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(SignType.label)
                .foregroundStyle(theme.primaryText.color)
                .frame(maxWidth: .infinity)
                .frame(minHeight: SignMetrics.primaryButtonHeight)
                .padding(.horizontal, 18)
                .contentShape(Capsule())
                .background(
                    LinearGradient(colors: [theme.primaryStart.color, theme.primaryEnd.color],
                                   startPoint: .leading, endPoint: .trailing), in: Capsule()
                )
        }
        .buttonStyle(SignPressStyle())
    }
}

public struct SignSecondaryButton: View {
    public let title: LocalizedStringKey
    public let theme: SignTheme
    public let action: () -> Void

    public init(_ title: LocalizedStringKey, theme: SignTheme, action: @escaping () -> Void) {
        self.title = title
        self.theme = theme
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(SignType.label)
                .foregroundStyle(theme.secondaryText.color)
                .frame(maxWidth: .infinity)
                .frame(minHeight: SignMetrics.minimumTapTarget)
                .padding(.horizontal, 16)
                .background(theme.secondaryFill.color, in: Capsule())
                .overlay(Capsule().strokeBorder(theme.secondaryBorder.color, lineWidth: 1))
        }
        .buttonStyle(SignPressStyle())
    }
}

public struct SignChip: View {
    public let title: LocalizedStringKey
    public let selected: Bool
    public let theme: SignTheme
    public let action: () -> Void

    public init(_ title: LocalizedStringKey, selected: Bool, theme: SignTheme,
                action: @escaping () -> Void) {
        self.title = title
        self.selected = selected
        self.theme = theme
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(SignType.caption)
                .foregroundStyle(selected ? theme.selectedText.color : theme.ink.color)
                .padding(.horizontal, 15)
                .frame(minHeight: SignMetrics.minimumTapTarget)
                .background(selected ? theme.selectedFill.color : theme.surface.color, in: Capsule())
                .overlay(Capsule().strokeBorder(selected ? theme.selectedBorder.color : theme.cardBorder.color))
        }
        .buttonStyle(SignPressStyle())
    }
}

public enum SignRoundActionKind: Equatable {
    case review, audio, zoom, known
}

public struct SignRoundActionButton: View {
    public let kind: SignRoundActionKind
    public let title: LocalizedStringKey
    public let theme: SignTheme
    public let wide: Bool
    public let action: () -> Void

    public init(kind: SignRoundActionKind, title: LocalizedStringKey,
                theme: SignTheme, wide: Bool = false, action: @escaping () -> Void) {
        self.kind = kind
        self.title = title
        self.theme = theme
        self.wide = wide
        self.action = action
    }

    private var symbol: String {
        switch kind {
        case .review: return "xmark"
        case .audio: return "speaker.wave.2.fill"
        case .zoom: return "plus.magnifyingglass"
        case .known: return "heart.fill"
        }
    }

    private var fill: SignColor {
        switch kind {
        case .review: return theme.reviewFill
        case .audio: return theme.audioFill
        case .zoom: return theme.zoomFill
        case .known: return theme.knownFill
        }
    }

    private var iconColor: SignColor {
        switch kind {
        case .review: return theme.reviewIcon
        case .audio: return theme.audioIcon
        case .zoom: return theme.zoomIcon
        case .known: return SignColor(0xFFFFFF)
        }
    }

    public var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(iconColor.color)
                    .frame(width: wide ? 92 : SignMetrics.roundActionDiameter,
                           height: SignMetrics.roundActionDiameter)
                    .background(fill.color, in: Capsule())
                Text(title)
                    .font(SignType.caption)
                    .foregroundStyle(theme.ink.color)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(minWidth: 68, minHeight: 78)
            .contentShape(Rectangle())
        }
        .buttonStyle(SignPressStyle())
    }
}

public struct SignPhotoCard<Content: View>: View {
    public let theme: SignTheme
    @ViewBuilder public let content: Content

    public init(theme: SignTheme, @ViewBuilder content: () -> Content) {
        self.theme = theme
        self.content = content()
    }

    public var body: some View {
        content
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: SignMetrics.cardCornerRadius))
            .overlay(RoundedRectangle(cornerRadius: SignMetrics.cardCornerRadius)
                .strokeBorder(theme.cardBorder.color, lineWidth: 2))
            .shadow(color: theme.overlay.color.opacity(0.18), radius: 20, y: 12)
    }
}

public struct SignProgressBar: View {
    public let progress: Double
    public let theme: SignTheme

    public init(progress: Double, theme: SignTheme) {
        self.progress = progress
        self.theme = theme
    }

    public var body: some View {
        GeometryReader { geometry in
            Capsule()
                .fill(theme.progressTrack.color)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(LinearGradient(colors: [theme.progressStart.color, theme.progressEnd.color],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: geometry.size.width * min(1, max(0, progress)))
                }
        }
        .frame(height: 7)
        .accessibilityValue("\(Int(min(1, max(0, progress)) * 100))%")
    }
}

public struct SignModalSurface<Content: View>: View {
    public let theme: SignTheme
    @ViewBuilder public let content: Content

    public init(theme: SignTheme, @ViewBuilder content: () -> Content) {
        self.theme = theme
        self.content = content()
    }

    public var body: some View {
        content
            .padding(22)
            .frame(maxWidth: .infinity)
            .background(theme.modal.color, in: RoundedRectangle(cornerRadius: SignMetrics.sheetCornerRadius))
            .foregroundStyle(theme.ink.color)
    }
}

public struct SignPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        let motion = SignMotionPolicy(reduceMotion: reduceMotion)
        return configuration.label
            .scaleEffect(configuration.isPressed ? motion.pressedScale : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

public struct SignMotionPolicy: Sendable {
    public let reduceMotion: Bool

    public init(reduceMotion: Bool) { self.reduceMotion = reduceMotion }

    public var pressedScale: CGFloat { reduceMotion ? 1 : 0.96 }
    public var cardExitDuration: Double { reduceMotion ? 0 : 0.22 }
    public var cardExitDelay: Double { reduceMotion ? 0 : 0.23 }
    public func cardRotationDegrees(horizontal: Double) -> Double {
        reduceMotion ? 0 : horizontal / 25
    }
}
