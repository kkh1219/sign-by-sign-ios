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
    public let palette: ThemePalette
    public private(set) var background: SignColor
    public private(set) var backgroundTop: SignColor
    public private(set) var backgroundBottom: SignColor
    public private(set) var surface: SignColor
    public private(set) var cardBorder: SignColor
    public private(set) var ink: SignColor
    public private(set) var muted: SignColor
    public private(set) var primaryStart: SignColor
    public private(set) var primaryEnd: SignColor
    public private(set) var primaryText: SignColor
    public private(set) var secondaryFill: SignColor
    public private(set) var secondaryBorder: SignColor
    public private(set) var secondaryText: SignColor
    public private(set) var selectedFill: SignColor
    public private(set) var selectedBorder: SignColor
    public private(set) var selectedText: SignColor
    public private(set) var tabSurface: SignColor
    public private(set) var tabInactive: SignColor
    public private(set) var progressTrack: SignColor
    public private(set) var progressStart: SignColor
    public private(set) var progressEnd: SignColor
    public private(set) var modal: SignColor
    public private(set) var overlay: SignColor
    public private(set) var reviewFill: SignColor
    public private(set) var reviewIcon: SignColor
    public private(set) var audioFill: SignColor
    public private(set) var audioIcon: SignColor
    public private(set) var zoomFill: SignColor
    public private(set) var zoomIcon: SignColor
    public private(set) var knownFill: SignColor

    public init(appearance: Appearance, palette: ThemePalette = .pink) {
        self.appearance = appearance
        self.palette = palette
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
        applyPalette()
    }

    private mutating func applyPalette() {
        guard palette != .pink else { return }
        let values: [UInt32]
        switch (palette, appearance) {
        case (.mint, .light): values = [0xF5FBF6,0xFCFFFC,0xEAF5EF,0xFFFFFD,0xD7EBDD,0x203B31,0x4D685C,0x23785A,0x2C765A,0xFFFFFF,0xE6F3E9,0xA4CEB3,0x1D694C,0xD7EFDD,0x398767,0x1F644A,0xF8FEF9,0x557568,0xD5EBDB,0x23785A,0x2C765A,0xFFFFFD,0x17352B,0xFCE9EC,0xAE4C59,0xE1F2ED,0x1C765B,0xF5EBD2,0x93670D,0x23785A]
        case (.mint, .dark): values = [0x0D1A16,0x14271F,0x102820,0x162720,0x365A47,0xEAF9EE,0xAACDB8,0x397C5E,0x3D7A5D,0xFFFFFF,0x244C3A,0x517F66,0xD5F6DF,0x285943,0x83BC91,0xE4FBE9,0x13231B,0xACCBB6,0x2A4C3A,0x61AC84,0x8CC49C,0x1E3428,0x08150F,0x553538,0xF5A8AD,0x254F42,0xB2F2CC,0x4C422B,0xF9D788,0x34785B]
        case (.lemon, .light): values = [0xFFFCF0,0xFFFEF9,0xFCF4D8,0xFFFDF5,0xEEDFA9,0x3D341D,0x6A5C32,0x8C5A12,0x97651A,0xFFFFFF,0xFBF2DA,0xDFC990,0x73530E,0xF8E9B5,0x9B761B,0x604707,0xFFFEF8,0x79683E,0xF5E9C4,0x9B6918,0xB68A30,0xFFFFF9,0x31280F,0xFCE9DB,0xA24E27,0xF7EFD4,0x77571A,0xFDE8B6,0x94600B,0x946319]
        case (.lemon, .dark): values = [0x1A180F,0x252216,0x292315,0x2B2718,0x64592C,0xFAF3D8,0xD3C491,0xD4A52F,0xC59132,0x221900,0x4A3C20,0x8E7030,0xF5DC90,0x584520,0xC69B3D,0xFDE6A1,0x252115,0xD2C391,0x554522,0xD3A441,0xE8C76B,0x332C1D,0x0E0C07,0x5A3C2B,0xF9B089,0x4C442A,0xF5E0A2,0x554327,0xF9D37F,0x8C5A12]
        case (.sky, .light): values = [0xF5FAFF,0xFDFEFF,0xEBF3FC,0xFFFFFF,0xD8E8F6,0x24354A,0x54677D,0x2B69A4,0x306D9D,0xFFFFFF,0xE9F3FB,0xB6D5EA,0x245C83,0xDCEFFC,0x4C8DB8,0x205A82,0xFBFDFF,0x5C7188,0xDCECF8,0x3275AA,0x558CB7,0xFFFFFF,0x1D334D,0xFCE9F0,0xB72552,0xE5EFFB,0x2D67A6,0xF5EEDB,0x9D6A11,0x2F70A4]
        case (.sky, .dark): values = [0x101924,0x17283A,0x182D43,0x1B2A3B,0x3B5B75,0xEBF5FF,0xB2CCDE,0x2B5B85,0x3B6E93,0xFFFFFF,0x263F55,0x507995,0xD5EDFF,0x2A4E6E,0x78ABCF,0xE5F5FF,0x152435,0xACC9DD,0x2D465E,0x5D9EC8,0x8AB8D5,0x21364B,0x09111D,0x51354A,0xF8B5CB,0x294763,0xC6E4FF,0x4C422D,0xF5D996,0x346B94]
        case (.pink, _): return
        }
        let colors = values.map(SignColor.init)
        background = colors[0]
        backgroundTop = colors[1]
        backgroundBottom = colors[2]
        surface = colors[3]
        cardBorder = colors[4]
        ink = colors[5]
        muted = colors[6]
        primaryStart = colors[7]
        primaryEnd = colors[8]
        primaryText = colors[9]
        secondaryFill = colors[10]
        secondaryBorder = colors[11]
        secondaryText = colors[12]
        selectedFill = colors[13]
        selectedBorder = colors[14]
        selectedText = colors[15]
        tabSurface = colors[16]
        tabInactive = colors[17]
        progressTrack = colors[18]
        progressStart = colors[19]
        progressEnd = colors[20]
        modal = colors[21]
        overlay = colors[22]
        reviewFill = colors[23]
        reviewIcon = colors[24]
        audioFill = colors[25]
        audioIcon = colors[26]
        zoomFill = colors[27]
        zoomIcon = colors[28]
        knownFill = colors[29]
    }
}
