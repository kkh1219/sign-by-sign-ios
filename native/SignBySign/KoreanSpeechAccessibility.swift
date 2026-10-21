import SwiftUI
import UIKit

/// Keeps SwiftUI typography while giving VoiceOver a Korean-language element.
extension View {
    func koreanSpeech(_ value: String, identifier: String? = nil) -> some View {
        accessibilityRepresentation {
            KoreanSpeechLabel(value: value, identifier: identifier)
        }
    }
}

private struct KoreanSpeechLabel: UIViewRepresentable {
    let value: String
    let identifier: String?

    func makeUIView(context: Context) -> UILabel {
        let label = UILabel()
        label.isAccessibilityElement = true
        label.accessibilityTraits = .staticText
        label.accessibilityLanguage = "ko-KR"
        return label
    }

    func updateUIView(_ label: UILabel, context: Context) {
        label.text = value
        label.accessibilityLabel = value
        label.accessibilityIdentifier = identifier
    }
}
