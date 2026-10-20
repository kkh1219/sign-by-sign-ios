import SwiftUI
import SignBySignCore

public struct SignColor: Equatable, Sendable {
    public let hex: UInt32

    public init(_ hex: UInt32) { self.hex = hex }

    public var color: Color {
        Color(.sRGB, red: Double((hex >> 16) & 0xff) / 255,
              green: Double((hex >> 8) & 0xff) / 255,
              blue: Double(hex & 0xff) / 255, opacity: 1)
    }

    public func contrastRatio(against other: SignColor) -> Double {
        let brighter = max(luminance, other.luminance)
        let darker = min(luminance, other.luminance)
        return (brighter + 0.05) / (darker + 0.05)
    }

    private var luminance: Double {
        let channels = [16, 8, 0].map { shift -> Double in
            let channel = Double((hex >> shift) & 0xff) / 255
            return channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]
    }
}

public enum SignMetrics {
    public static let minimumTapTarget: CGFloat = 44
    public static let primaryButtonHeight: CGFloat = 56
    public static let roundActionDiameter: CGFloat = 58
    public static let cardCornerRadius: CGFloat = 28
    public static let sheetCornerRadius: CGFloat = 26
    public static let horizontalInset: CGFloat = 22
}

public struct SignTheme: Sendable {
    public let appearance: Appearance
    public let background: SignColor
    public let backgroundTop: SignColor
    public let backgroundBottom: SignColor
    public let surface: SignColor
    public let cardBorder: SignColor
    public let ink: SignColor
    public let muted: SignColor
    public let primaryStart: SignColor
    public let primaryEnd: SignColor
    public let primaryText: SignColor
    public let secondaryFill: SignColor
    public let secondaryBorder: SignColor
    public let secondaryText: SignColor
    public let selectedFill: SignColor
    public let selectedBorder: SignColor
    public let selectedText: SignColor
    public let tabSurface: SignColor
    public let tabInactive: SignColor
    public let progressTrack: SignColor
    public let progressStart: SignColor
    public let progressEnd: SignColor
    public let modal: SignColor
    public let overlay: SignColor
    public let reviewFill: SignColor
    public let reviewIcon: SignColor
    public let audioFill: SignColor
    public let audioIcon: SignColor
    public let zoomFill: SignColor
    public let zoomIcon: SignColor
    public let knownFill: SignColor

    public init(appearance: Appearance) {
        self.appearance = appearance
        if appearance == .light {
            background = SignColor(0xFFF8F7)
            backgroundTop = SignColor(0xFFFDFA)
            backgroundBottom = SignColor(0xFFF5F5)
            surface = SignColor(0xFFF9F6)
            cardBorder = SignColor(0xFFF6F8)
            ink = SignColor(0x34272D)
            muted = SignColor(0x77646D)
            primaryStart = SignColor(0xFF4D79)
            primaryEnd = SignColor(0xFFA07A)
            primaryText = SignColor(0x211519)
            secondaryFill = SignColor(0xFFF0F4)
            secondaryBorder = SignColor(0xFFC8D7)
            secondaryText = SignColor(0xA5224E)
            selectedFill = SignColor(0xFFE8EF)
            selectedBorder = SignColor(0xFF8EAA)
            selectedText = SignColor(0xA5224E)
            tabSurface = SignColor(0xFFFDFA)
            tabInactive = SignColor(0x75626D)
            progressTrack = SignColor(0xFCE4EA)
            progressStart = SignColor(0xFF4D79)
            progressEnd = SignColor(0xFFA07A)
            modal = SignColor(0xFFFFFF)
            overlay = SignColor(0x38212B)
            reviewFill = SignColor(0xFFE8EC)
            reviewIcon = SignColor(0xC9184F)
            audioFill = SignColor(0xF3E8FF)
            audioIcon = SignColor(0x7621CB)
            zoomFill = SignColor(0xFFF1D6)
            zoomIcon = SignColor(0xA55700)
            knownFill = SignColor(0xFF4D79)
        } else {
            background = SignColor(0x100F16)
            backgroundTop = SignColor(0x191720)
            backgroundBottom = SignColor(0x211923)
            surface = SignColor(0x17151E)
            cardBorder = SignColor(0x604558)
            ink = SignColor(0xF5EAF1)
            muted = SignColor(0xC3ADBA)
            primaryStart = SignColor(0xB43462)
            primaryEnd = SignColor(0x965249)
            primaryText = SignColor(0xFFFFFF)
            secondaryFill = SignColor(0x392637)
            secondaryBorder = SignColor(0x86506C)
            secondaryText = SignColor(0xFFD2DF)
            selectedFill = SignColor(0x553047)
            selectedBorder = SignColor(0xE27C9F)
            selectedText = SignColor(0xFFE0EA)
            tabSurface = SignColor(0x17151E)
            tabInactive = SignColor(0xBBA6B3)
            progressTrack = SignColor(0x4B3447)
            progressStart = SignColor(0xDF638D)
            progressEnd = SignColor(0xE69A83)
            modal = SignColor(0x2A202D)
            overlay = SignColor(0x08070C)
            reviewFill = SignColor(0x4E273B)
            reviewIcon = SignColor(0xFF9CBE)
            audioFill = SignColor(0x3D2D55)
            audioIcon = SignColor(0xD5ACFF)
            zoomFill = SignColor(0x4B362C)
            zoomIcon = SignColor(0xFFCA79)
            knownFill = SignColor(0xB83768)
        }
    }
}
