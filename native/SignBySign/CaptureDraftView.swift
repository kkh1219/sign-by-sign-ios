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
    let savePersonalSign: SavePersonalSign
    let discardDraft: (PersonalPhotoDraft) async throws -> Void
    let onDiscarded: () -> Void
    let onSaved: (SignCard) -> Void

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
    @State private var isSaving = false
    @State private var saveErrorKey: String?
    @State private var mustRetakePhoto = false

    private var needsFallback: Bool {
        mustRetakePhoto || analysisErrorKey != nil || analysisResult?.found == false || offlineOutcome != nil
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
                .disabled(isDiscarding || isSaving)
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
                    if let saveErrorKey {
                        Text(LocalizedStringKey(saveErrorKey))
                            .foregroundStyle(theme.reviewIcon.color)
                            .accessibilityIdentifier("capture.saveError")
                    }
                    if discardFailed {
                        Text("capture.discardError")
                            .foregroundStyle(theme.reviewIcon.color)
                            .accessibilityIdentifier("capture.discardError")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 20)
            }
            if showManualEntry && !mustRetakePhoto {
                SignPrimaryButton("capture.saveSign", theme: theme, action: save)
                    .disabled(isSaving || isAnalyzing || isDiscarding)
                    .accessibilityIdentifier("capture.saveSign")
                    .padding(.bottom, 8)
            }
            SignSecondaryButton(needsFallback ? "capture.newPhoto" : "capture.discard",
                                theme: theme, action: discard)
                .disabled(isDiscarding || isSaving)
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
                        .koreanSpeech(analysisResult.korean)
                    let language: AppLanguage = locale.identifier.hasPrefix("ja") ? .ja : .en
                    if let meaning = analysisResult.localized[language] {
                        Text(meaning.meaning).font(SignType.body)
                        Text(meaning.context).font(SignType.caption)
                            .foregroundStyle(theme.muted.color)
                    }
                    if analysisResult.uncertain {
                        Text("capture.analysisUncertain").font(SignType.caption)
                            .foregroundStyle(theme.reviewIcon.color)
                        if !analysisResult.uncertaintyReason.isEmpty {
                            Text(analysisResult.uncertaintyReason).font(SignType.caption)
                                .foregroundStyle(theme.reviewIcon.color)
                        }
                    }
                    Text("capture.analysisDraftNote").font(SignType.caption)
                        .foregroundStyle(theme.muted.color)
                    if !analysisResult.alternatives.isEmpty {
                        Text("capture.alternatives").font(SignType.label)
                        ForEach(analysisResult.alternatives, id: \.self) { alternative in
                            Button(alternative) {
                                manualDraft.korean = alternative
                                manualDraft.meaning = ""
                                manualDraft.category = nil
                                showManualEntry = true
                                saveErrorKey = nil
                            }
                            .accessibilityIdentifier("capture.alternative")
                        }
                    }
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
        } else if showManualEntry {
            manualEntry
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
                        manualDraft.place = defaultPlace
                        showManualEntry = true
                        saveErrorKey = nil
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
                manualDraft = OfflineSignDraft(place: defaultPlace)
                showManualEntry = true
                saveErrorKey = nil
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
            countLabel(manualDraft.korean.count, max: 80)
            TextField("capture.manualMeaning", text: $manualDraft.meaning)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("capture.manualMeaning")
            countLabel(manualDraft.meaning.count, max: 120)
            Picker("capture.manualCategory", selection: $manualDraft.category) {
                Text("capture.categoryUndecided").tag(SignCategory?.none)
                ForEach(SignCategory.allCases, id: \.self) { category in
                    Text(categoryTitle(category))
                        .tag(Optional(category))
                }
            }
            .accessibilityIdentifier("capture.manualCategory")
            TextField("capture.manualPlace", text: $manualDraft.place)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("capture.manualPlace")
            countLabel(manualDraft.place.count, max: 80)
            TextField("capture.manualNote", text: $manualDraft.note, axis: .vertical)
                .lineLimit(2...4)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("capture.manualNote")
            countLabel(manualDraft.note.count, max: 240)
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

    private var defaultPlace: String {
        AppLocalization.string("capture.defaultPlace", locale: locale)
    }

    private func countLabel(_ count: Int, max: Int) -> some View {
        Text("\(count)/\(max)")
            .font(SignType.caption)
            .foregroundStyle(count > max ? theme.reviewIcon.color : theme.muted.color)
    }

    private func categoryTitle(_ category: SignCategory) -> LocalizedStringKey {
        let key: String = switch category {
        case .transport: "category.transport"
        case .restrooms: "category.restrooms"
        case .safety: "category.safety"
        case .health: "category.health"
        case .restaurants: "category.restaurants"
        case .cafes: "category.cafes"
        case .shopping: "category.shopping"
        case .sights: "category.sights"
        case .stay: "category.stay"
        }
        return LocalizedStringKey(key)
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
                    if result.found {
                        let language: AppLanguage = locale.identifier.hasPrefix("ja") ? .ja : .en
                        let place = manualDraft.place.isEmpty ? defaultPlace : manualDraft.place
                        let note = manualDraft.note
                        manualDraft = OfflineSignDraft(
                            korean: result.korean,
                            meaning: result.localized[language]?.meaning ?? "",
                            category: result.category, place: place, note: note
                        )
                        showManualEntry = true
                        saveErrorKey = nil
                    }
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

    private func save() {
        guard showManualEntry && !isSaving else { return }
        isSaving = true
        saveErrorKey = nil
        let input = manualDraft
        let result = analysisResult
        let language: AppLanguage = locale.identifier.hasPrefix("ja") ? .ja : .en
        Task { @MainActor in
            defer { isSaving = false }
            do {
                let card = try await savePersonalSign.execute(draft: draft, input: input,
                                                               language: language, analysis: result)
                onSaved(card)
            } catch let error as PersonalSignSaveError {
                switch error {
                case .invalidKorean: saveErrorKey = "capture.saveInvalidKorean"
                case .missingMeaning: saveErrorKey = "capture.saveMissingMeaning"
                case .missingCategory: saveErrorKey = "capture.saveMissingCategory"
                case .koreanTooLong, .meaningTooLong, .placeTooLong, .noteTooLong:
                    saveErrorKey = "capture.saveTooLong"
                case .duplicateID, .photoFailed, .metadataFailed: saveErrorKey = "capture.saveFailed"
                case .rollbackFailed:
                    mustRetakePhoto = true
                    saveErrorKey = "capture.saveRollbackFailed"
                }
            } catch { saveErrorKey = "capture.saveFailed" }
        }
    }

    private func discard() {
        guard !isDiscarding && !isSaving else { return }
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
