import SignBySignCore
import SignBySignDesignSystem
import SwiftUI
import UIKit

struct CaptureDraftView: View {
    @Environment(\.locale) private var locale
    let theme: SignTheme
    let draft: PersonalPhotoDraft
    let analysisFlow: SignAnalysisFlow
    let offlineTextCandidates: LoadOfflineTextCandidates
    let discardDraft: (PersonalPhotoDraft) async throws -> Void
    let onDiscarded: () -> Void

    @State private var isDiscarding = false
    @State private var discardFailed = false
    @State private var consented = false
    @State private var isAnalyzing = false
    @State private var analysisResult: SignAnalysisResult?
    @State private var analysisErrorKey: String?
    @State private var offlineOutcome: OfflineTextCandidates?
    @State private var isRecognizing = false
    @State private var ocrRequestID = UUID()
    @State private var showManualEntry = false
    @State private var manualDraft = OfflineSignDraft()

    private var needsFallback: Bool {
        analysisErrorKey != nil || analysisResult?.found == false || offlineOutcome != nil
    }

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
            SignSecondaryButton(needsFallback ? "capture.newPhoto" : "capture.discard",
                                theme: theme, action: discard)
                .disabled(isDiscarding)
                .accessibilityIdentifier("capture.discard")
                .padding(.bottom, 12)
        }
        .padding(.horizontal, SignMetrics.horizontalInset)
        .padding(.top, 12)
        .onDisappear {
            ocrRequestID = UUID()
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
                              action: { analyze() })
                .disabled(isAnalyzing)
                .accessibilityIdentifier("capture.analyze")
        }
        if analysisResult?.found != true {
            offlineContent
        }
    }

    @ViewBuilder
    private var offlineContent: some View {
        if isRecognizing {
            ProgressView("capture.ocrReading")
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("capture.ocrProgress")
        } else if offlineOutcome == nil {
            SignSecondaryButton("capture.readOnDevice", theme: theme, action: loadOCR)
                .accessibilityIdentifier("capture.readOnDevice")
        }
        if let offlineOutcome {
            Text("capture.ocrOnlyNote")
                .font(SignType.caption)
                .foregroundStyle(theme.muted.color)
            switch offlineOutcome {
            case .candidates(let texts):
                Text("capture.ocrCandidates").font(SignType.label)
                ForEach(texts, id: \.self) { text in
                    Button(text) {
                        manualDraft = .fromOCR(text)
                        showManualEntry = true
                    }
                    .buttonStyle(SignPressStyle())
                    .frame(maxWidth: .infinity, minHeight: SignMetrics.minimumTapTarget,
                           alignment: .leading)
                    .padding(.horizontal, 16)
                    .background(theme.secondaryFill.color, in: RoundedRectangle(cornerRadius: 14))
                    .accessibilityIdentifier("capture.ocrCandidate")
                }
            case .noText:
                Text("capture.ocrNoText").foregroundStyle(theme.reviewIcon.color)
            case .unavailable:
                Text("capture.ocrUnavailable").foregroundStyle(theme.reviewIcon.color)
            case .failed:
                Text("capture.ocrFailed").foregroundStyle(theme.reviewIcon.color)
            }
        }
        if !showManualEntry {
            SignSecondaryButton("capture.enterManually", theme: theme) {
                manualDraft = OfflineSignDraft()
                showManualEntry = true
            }
            .accessibilityIdentifier("capture.enterManually")
        } else {
            manualEntry
        }
    }

    private var manualEntry: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("capture.manualDraftTitle").font(SignType.label)
                .accessibilityIdentifier("capture.manualDraftTitle")
            TextField("capture.manualKorean", text: $manualDraft.korean)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("capture.manualKorean")
            TextField("capture.manualMeaning", text: $manualDraft.meaning)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("capture.manualMeaning")
            Picker("capture.manualCategory", selection: $manualDraft.category) {
                Text("capture.categoryUndecided").tag(SignCategory?.none)
                ForEach(SignCategory.allCases, id: \.self) { category in
                    Text(LocalizedStringKey("category.\(String(describing: category))"))
                        .tag(Optional(category))
                }
            }
            .accessibilityIdentifier("capture.manualCategory")
            Text("capture.manualDraftNote")
                .font(SignType.caption)
                .foregroundStyle(theme.muted.color)
            if consented && manualDraft.korean.range(of: "[가-힣]", options: .regularExpression) != nil {
                SignSecondaryButton("capture.suggestForText", theme: theme) {
                    analyze(focusKorean: manualDraft.korean)
                }
                .disabled(isAnalyzing)
                .accessibilityIdentifier("capture.suggestForText")
            }
        }
    }

    private func loadOCR() {
        guard !isRecognizing else { return }
        isRecognizing = true
        let requestID = UUID()
        ocrRequestID = requestID
        let image = draft.previewData
        Task { @MainActor in
            let outcome = await offlineTextCandidates.execute(image)
            guard ocrRequestID == requestID else { return }
            offlineOutcome = outcome
            isRecognizing = false
        }
    }

    private func analyze(focusKorean: String? = nil) {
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
                                                                languages: [.en, .ja],
                                                                focusKorean: focusKorean) {
                    analysisResult = result
                    if !result.found && offlineOutcome == nil { loadOCR() }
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
            if analysisErrorKey != nil && offlineOutcome == nil { loadOCR() }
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
