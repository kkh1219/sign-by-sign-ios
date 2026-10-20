import SignBySignCore
import SignBySignDesignSystem
import SwiftUI
import UIKit

struct CaptureDraftView: View {
    let theme: SignTheme
    let draft: PersonalPhotoDraft
    let discardDraft: (PersonalPhotoDraft) async throws -> Void
    let onDiscarded: () -> Void

    @State private var isDiscarding = false
    @State private var discardFailed = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: discard) {
                    Image(systemName: "xmark")
                        .frame(width: 44, height: 44)
                        .background(theme.secondaryFill.color, in: Circle())
                }
                .accessibilityLabel(Text("common.close"))
                .accessibilityIdentifier("capture.draftClose")
                .disabled(isDiscarding)
                Spacer()
                Text("capture.draftHeader").font(SignType.label)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("capture.previewTitle")
                        .font(SignType.title)
                        .accessibilityIdentifier("capture.previewTitle")
                    Text("capture.previewBody")
                        .font(SignType.body)
                        .foregroundStyle(theme.muted.color)
                    if let image = UIImage(data: draft.previewData) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                            .frame(maxHeight: 460)
                            .clipShape(RoundedRectangle(cornerRadius: 24))
                            .accessibilityLabel(Text("capture.previewPhoto"))
                            .accessibilityIdentifier("capture.previewPhoto")
                    }
                    Text("capture.previewNote")
                        .font(SignType.caption)
                        .foregroundStyle(theme.muted.color)
                    if discardFailed {
                        Text("capture.discardError")
                            .foregroundStyle(theme.reviewIcon.color)
                            .accessibilityIdentifier("capture.discardError")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 20)
            }
            SignSecondaryButton("capture.discard", theme: theme, action: discard)
                .disabled(isDiscarding)
                .accessibilityIdentifier("capture.discard")
                .padding(.bottom, 12)
        }
        .padding(.horizontal, SignMetrics.horizontalInset)
        .padding(.top, 12)
    }

    private func discard() {
        guard !isDiscarding else { return }
        isDiscarding = true
        discardFailed = false
        Task { @MainActor in
            defer { isDiscarding = false }
            do {
                try await discardDraft(draft)
                onDiscarded()
            } catch { discardFailed = true }
        }
    }
}
