import SignBySignCore
import SignBySignDesignSystem
import SwiftUI
import UIKit

struct MySignsView: View {
    @Environment(\.locale) private var locale
    let theme: SignTheme
    let loadSigns: LoadPersonalSigns
    let photoURL: (PhotoReference) -> URL?
    let onCapture: () -> Void

    @State private var cards: [SignCard]?
    @State private var selectedCard: SignCard?
    @State private var loadFailed = false
    @State private var reloadID = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("mySigns.eyebrow")
                    .font(SignType.caption)
                    .foregroundStyle(theme.selectedText.color)
                Text("tab.mySigns")
                    .font(SignType.title)
                    .accessibilityIdentifier("mySigns.title")
                if let cards {
                    if cards.isEmpty {
                        emptyState
                    } else {
                        Text(AppLocalization.count(cards.count, key: "mySigns.count", locale: locale))
                            .font(SignType.body)
                            .foregroundStyle(theme.muted.color)
                        ForEach(cards) { card in
                            Button { selectedCard = card } label: { row(card) }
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
                        let language = AppLanguage(rawValue: locale.language.languageCode?.identifier ?? "en") ?? .en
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
                    }
                    .padding(SignMetrics.horizontalInset)
                }
                .navigationTitle(Text("mySigns.detailTitle"))
                .toolbar { ToolbarItem(placement: .confirmationAction) {
                    Button("common.close") { selectedCard = nil }
                } }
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
                let language = AppLanguage(rawValue: locale.language.languageCode?.identifier ?? "en") ?? .en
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
}
