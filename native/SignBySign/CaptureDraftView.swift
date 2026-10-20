import SignBySignCore
import SignBySignDesignSystem
import SwiftUI
import UIKit

struct CaptureDraftView: View {
    @Environment(\.locale) private var locale
    let theme: SignTheme
    let draft: PersonalPhotoDraft
    let analysisFlow: SignAnalysisFlow
    let discardDraft: (PersonalPhotoDraft) async throws -> Void
    let onDiscarded: () -> Void

    @State private var isDiscarding = false
    @State private var discardFailed = false
    @State private var consented = false
    @State private var isAnalyzing = false
    @State private var analysisResult: SignAnalysisResult?
    @State private var analysisErrorKey: String?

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
                    analysisContent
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
        .onDisappear {
            Task { await analysisFlow.cancel(draftID: draft.fileName) }
        }
    }

    @ViewBuilder
    private var analysisContent: some View {
        if let analysisResult {
            if analysisResult.found {
                VStack(alignment: .leading, spacing: 8) {
                    Text("capture.analysisSuggestion").font(SignType.caption)
                        .foregroundStyle(theme.muted.color)
                    Text(analysisResult.korean).font(SignType.heading)
                    let language: AppLanguage = locale.identifier.hasPrefix("ja") ? .ja : .en
                    if let meaning = analysisResult.localized[language] {
                        Text(meaning.meaning).font(SignType.body)
                        Text(meaning.context).font(SignType.caption)
                            .foregroundStyle(theme.muted.color)
                    }
                    if analysisResult.uncertain {
                        Text("capture.analysisUncertain").font(SignType.caption)
                            .foregroundStyle(theme.reviewIcon.color)
                    }
                    Text("capture.analysisDraftNote").font(SignType.caption)
                        .foregroundStyle(theme.muted.color)
                }
                .accessibilityIdentifier("capture.analysisResult")
            } else {
                Text("capture.analysisNoSign")
                    .foregroundStyle(theme.reviewIcon.color)
                    .accessibilityIdentifier("capture.analysisNoSign")
            }
        } else {
            Text("capture.analysisDisclosure")
                .font(SignType.caption)
                .foregroundStyle(theme.muted.color)
            Toggle("capture.analysisConsent", isOn: $consented)
                .disabled(isAnalyzing)
                .accessibilityIdentifier("capture.analysisConsent")
        }
        if isAnalyzing {
            ProgressView("capture.analyzing")
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("capture.analysisProgress")
        }
        if let analysisErrorKey {
            Text(LocalizedStringKey(analysisErrorKey))
                .font(SignType.body)
                .foregroundStyle(theme.reviewIcon.color)
                .accessibilityIdentifier("capture.analysisError")
        }
        if consented {
            SignPrimaryButton(analysisResult == nil && analysisErrorKey == nil
                              ? "capture.analyze" : "capture.retryAnalysis", theme: theme,
                              action: analyze)
                .disabled(isAnalyzing)
                .accessibilityIdentifier("capture.analyze")
        }
    }

    private func analyze() {
        guard consented && !isAnalyzing else { return }
        isAnalyzing = true
        analysisErrorKey = nil
        analysisResult = nil
        let fileName = draft.fileName
        let data = draft.previewData
        Task { @MainActor in
            defer { isAnalyzing = false }
            do {
                if let result = try await analysisFlow.analyze(draftID: fileName, image: data,
                                                                languages: [.en, .ja]) {
                    analysisResult = result
                }
            } catch is CancellationError {
                // Closing or replacing the photo should not show an error.
            } catch let error as SignAnalysisError {
                switch error {
                case .offline: analysisErrorKey = "capture.analysisOffline"
                case .timedOut: analysisErrorKey = "capture.analysisTimeout"
                case .rateLimited: analysisErrorKey = "capture.analysisRateLimited"
                case .unavailable: analysisErrorKey = "capture.analysisUnavailable"
                case .rejected: analysisErrorKey = "capture.analysisRejected"
                case .invalidResponse, .serverFailure: analysisErrorKey = "capture.analysisFailed"
                }
            } catch { analysisErrorKey = "capture.analysisFailed" }
        }
    }

    private func discard() {
        guard !isDiscarding else { return }
        isDiscarding = true
        discardFailed = false
        Task { @MainActor in
            await analysisFlow.cancel(draftID: draft.fileName)
            defer { isDiscarding = false }
            do {
                try await discardDraft(draft)
                onDiscarded()
            } catch { discardFailed = true }
        }
    }
}
