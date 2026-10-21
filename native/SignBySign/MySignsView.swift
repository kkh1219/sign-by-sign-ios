import SignBySignCore
import SignBySignDesignSystem
import SwiftUI
import UIKit

struct MySignsView: View {
    @Environment(\.locale) private var locale
    let theme: SignTheme
    let loadSigns: LoadPersonalSigns
    let editSign: EditPersonalSign
    let deleteSign: DeletePersonalSign
    let cleanupPhotos: CleanupOrphanedPersonalPhotos
    let photoURL: (PhotoReference) -> URL?
    let onCapture: () -> Void
    let onPractice: () -> Void
    let onDeleted: (CardID) -> Void

    @State private var cards: [SignCard]?
    @State private var selectedCard: SignCard?
    @State private var loadFailed = false
    @State private var reloadID = 0
    @State private var isEditing = false
    @State private var meaningInput = ""
    @State private var placeInput = ""
    @State private var noteInput = ""
    @State private var isBusy = false
    @State private var showDeleteConfirmation = false
    @State private var actionError: String?
    @State private var photoCleanupPending = false

    private var language: AppLanguage {
        AppLanguage(rawValue: locale.language.languageCode?.identifier ?? "en") ?? .en
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("mySigns.eyebrow")
                    .font(SignType.caption)
                    .foregroundStyle(theme.selectedText.color)
                Text("tab.mySigns")
                    .font(SignType.title)
                    .accessibilityIdentifier("mySigns.title")
                if photoCleanupPending {
                    Text("mySigns.photoCleanupPending").font(SignType.caption)
                    SignSecondaryButton("mySigns.retryCleanup", theme: theme) {
                        Task { await retryPhotoCleanup() }
                    }
                }
                if let cards {
                    if cards.isEmpty {
                        emptyState
                    } else {
                        Text(AppLocalization.count(cards.count, key: "mySigns.count", locale: locale))
                            .font(SignType.body)
                            .foregroundStyle(theme.muted.color)
                        SignPrimaryButton("sessionSetup.personalAction", theme: theme, action: onPractice)
                            .accessibilityIdentifier("mySigns.practice")
                        ForEach(cards) { card in
                            Button { openDetail(card) } label: { row(card) }
                                .buttonStyle(SignPressStyle())
                                .accessibilityIdentifier("mySigns.card.\(card.id)")
                        }
                    }
                } else if loadFailed {
                    Text("mySigns.loadError")
                    SignSecondaryButton("common.retry", theme: theme) { reloadID += 1 }
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, SignMetrics.horizontalInset)
            .padding(.top, 24)
            .padding(.bottom, 30)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task(id: reloadID) {
            do {
                cards = try await loadSigns.execute()
                loadFailed = false
            } catch {
                cards = nil
                loadFailed = true
            }
        }
        .sheet(item: $selectedCard) { card in
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 15) {
                        photo(card)
                            .frame(maxHeight: 390)
                        Text(card.korean).font(SignType.title)
                            .koreanSpeech(card.korean)
                        if let meaning = card.meaning(for: language), meaning.status != .missing {
                            Text(meaning.meaning).font(SignType.heading)
                            if meaning.status == .aiDraft {
                                Text("mySigns.aiDraft").font(SignType.caption)
                                    .foregroundStyle(theme.reviewIcon.color)
                            }
                            if !meaning.context.isEmpty { Text(meaning.context).font(SignType.body) }
                        } else {
                            Text("mySigns.meaningPending")
                                .font(SignType.body)
                                .foregroundStyle(theme.muted.color)
                        }
                        if let place = card.place(for: language) {
                            Label(place, systemImage: "mappin.circle")
                        }
                        if let note = card.notes?[language], !note.isEmpty {
                            Text("mySigns.note").font(SignType.caption)
                            Text(note).font(SignType.body)
                        }
                        if isEditing {
                            TextField("mySigns.meaningField", text: $meaningInput)
                                .textFieldStyle(.roundedBorder)
                                .accessibilityIdentifier("mySigns.meaningInput")
                            TextField("mySigns.placeField", text: $placeInput)
                                .textFieldStyle(.roundedBorder)
                                .accessibilityIdentifier("mySigns.placeInput")
                            TextField("mySigns.noteField", text: $noteInput, axis: .vertical)
                                .textFieldStyle(.roundedBorder)
                                .accessibilityIdentifier("mySigns.noteInput")
                            SignPrimaryButton("mySigns.saveChanges", theme: theme) {
                                Task { await saveEdit(cardID: card.id) }
                            }
                            .disabled(isBusy)
                            .accessibilityIdentifier("mySigns.saveChanges")
                            SignSecondaryButton("common.cancel", theme: theme) { isEditing = false }
                        } else {
                            SignSecondaryButton("mySigns.edit", theme: theme) { beginEditing(card) }
                                .accessibilityIdentifier("mySigns.edit")
                            Button("mySigns.delete", role: .destructive) {
                                showDeleteConfirmation = true
                            }
                            .disabled(isBusy)
                            .accessibilityIdentifier("mySigns.delete")
                        }
                        if let actionError {
                            Text(LocalizedStringKey(actionError))
                                .foregroundStyle(theme.reviewIcon.color)
                                .accessibilityIdentifier("mySigns.actionError")
                        }
                    }
                    .padding(SignMetrics.horizontalInset)
                }
                .navigationTitle(Text("mySigns.detailTitle"))
                .toolbar { ToolbarItem(placement: .confirmationAction) {
                    Button("common.close") { selectedCard = nil }
                        .disabled(isBusy)
                } }
                .alert("mySigns.deleteConfirmTitle", isPresented: $showDeleteConfirmation) {
                    Button("common.cancel", role: .cancel) {}
                    Button("mySigns.delete", role: .destructive) {
                        Task { await delete(cardID: card.id) }
                    }
                } message: { Text("mySigns.deleteConfirmBody") }
                .onChange(of: locale.identifier) { _ in
                    if isEditing { beginEditing(card) }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 15) {
            Image(systemName: "camera.on.rectangle")
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(theme.progressStart.color)
            Text("mySigns.emptyTitle").font(SignType.heading)
            Text("mySigns.emptyBody")
                .font(SignType.body)
                .foregroundStyle(theme.muted.color)
                .multilineTextAlignment(.center)
            SignSecondaryButton("mySigns.capture", theme: theme, action: onCapture)
                .accessibilityIdentifier("mySigns.capture")
        }
        .frame(maxWidth: .infinity)
        .padding(26)
        .background(theme.surface.color, in: RoundedRectangle(cornerRadius: 22))
    }

    private func row(_ card: SignCard) -> some View {
        HStack(spacing: 13) {
            photo(card)
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 5) {
                Text(card.korean).font(SignType.label)
                    .koreanSpeech(card.korean)
                let meaning = card.meaning(for: language)
                let displayMeaning = meaning.flatMap { $0.status == .missing ? nil : $0.meaning }
                Text(displayMeaning ?? AppLocalization.string("mySigns.meaningPending", locale: locale))
                    .font(SignType.caption)
                    .foregroundStyle(theme.muted.color)
                    .lineLimit(2)
                if meaning?.status == .aiDraft {
                    Text("mySigns.aiDraft").font(SignType.caption)
                        .foregroundStyle(theme.reviewIcon.color)
                }
                if let place = card.place(for: language), !place.isEmpty {
                    Text(place).font(SignType.caption).foregroundStyle(theme.muted.color)
                }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption)
        }
        .padding(10)
        .background(theme.surface.color, in: RoundedRectangle(cornerRadius: 16))
    }

    private func photo(_ card: SignCard) -> some View {
        Group {
            if let url = photoURL(card.photo), let image = UIImage(contentsOfFile: url.path) {
                Image(uiImage: image).resizable().scaledToFill().clipped()
            } else {
                Image(systemName: "photo")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(theme.secondaryFill.color)
            }
        }
        .accessibilityLabel(Text("mySigns.photo"))
    }

    private func openDetail(_ card: SignCard) {
        isEditing = false
        actionError = nil
        selectedCard = card
    }

    private func beginEditing(_ card: SignCard) {
        meaningInput = card.meanings[language]?.meaning ?? ""
        placeInput = card.places?[language] ?? ""
        noteInput = card.notes?[language] ?? ""
        actionError = nil
        isEditing = true
    }

    private func saveEdit(cardID: CardID) async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let updated = try await editSign.execute(
                cardID: cardID, language: language,
                input: PersonalSignEditInput(meaning: meaningInput,
                                             place: placeInput, note: noteInput))
            selectedCard = updated
            cards = cards?.map { $0.id == cardID ? updated : $0 }
            isEditing = false
            actionError = nil
        } catch PersonalSignEditError.missingMeaning {
            actionError = "mySigns.meaningRequired"
        } catch PersonalSignEditError.meaningTooLong {
            actionError = "mySigns.meaningTooLong"
        } catch PersonalSignEditError.placeTooLong {
            actionError = "mySigns.placeTooLong"
        } catch PersonalSignEditError.noteTooLong {
            actionError = "mySigns.noteTooLong"
        } catch {
            actionError = "mySigns.saveError"
        }
    }

    private func delete(cardID: CardID) async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let outcome = try await deleteSign.execute(cardID: cardID)
            if case .deleted(_, let pending) = outcome {
                photoCleanupPending = photoCleanupPending || pending
            }
            cards?.removeAll { $0.id == cardID }
            selectedCard = nil
            onDeleted(cardID)
            actionError = nil
        } catch {
            actionError = "mySigns.deleteError"
        }
    }

    private func retryPhotoCleanup() async {
        do {
            try await cleanupPhotos.execute()
            photoCleanupPending = false
        } catch {
            photoCleanupPending = true
        }
    }
}
