import SwiftUI
import SignBySignCore
import SignBySignDesignSystem

struct SessionSetupView: View {
    @Environment(\.locale) private var locale
    let theme: SignTheme
    let setup: PreparedStudySession
    let startSession: StartStudySession
    let onBack: () -> Void
    let onStarted: (StudySession) -> Void

    @State private var selectedCount: Int?
    @State private var showReplaceConfirmation = false
    @State private var errorKey: String?
    @State private var isStarting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                        .background(theme.secondaryFill.color, in: Circle())
                }
                .accessibilityLabel(Text("common.back"))
                .accessibilityIdentifier("shell.dismiss")
                Spacer()
            }
            Text("sessionSetup.title")
                .font(SignType.title)
                .accessibilityIdentifier("sessionSetup.title")
            Text(scopeTitle)
                .font(SignType.label)
                .foregroundStyle(theme.muted.color)
            Text(countText(setup.cardIDs.count, key: "sessionSetup.available"))
                .font(SignType.body)
                .foregroundStyle(theme.muted.color)

            ScrollView {
                VStack(spacing: 12) {
                    ForEach(setup.countOptions.choices, id: \.self) { count in
                        let selected = selectedCount == count
                        Button { selectedCount = count } label: {
                            HStack {
                                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selected ? theme.progressStart.color : theme.muted.color)
                                Text(count == setup.countOptions.total
                                     ? countText(count, key: "sessionSetup.all")
                                     : countText(count, key: "sessionSetup.count"))
                                Spacer()
                            }
                            .font(SignType.label)
                            .padding(18)
                            .frame(maxWidth: .infinity, minHeight: 62)
                            .background(selected ? theme.selectedFill.color : theme.surface.color,
                                        in: RoundedRectangle(cornerRadius: 18))
                            .overlay(RoundedRectangle(cornerRadius: 18)
                                .strokeBorder(selected ? theme.selectedBorder.color : theme.cardBorder.color))
                        }
                        .buttonStyle(SignPressStyle())
                        .accessibilityIdentifier("sessionSetup.choice.\(count)")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
            if let errorKey {
                Text(LocalizedStringKey(errorKey))
                    .foregroundStyle(theme.reviewIcon.color)
                    .accessibilityIdentifier("sessionSetup.error")
            }
        }
        .padding(.horizontal, SignMetrics.horizontalInset)
        .padding(.top, 15)
        .safeAreaInset(edge: .bottom) {
            if let selectedCount {
                SignPrimaryButton(LocalizedStringKey(countText(selectedCount, key: "sessionSetup.start")),
                                  theme: theme) { start(replaceExisting: false) }
                    .disabled(isStarting)
                    .accessibilityIdentifier("sessionSetup.start")
                    .padding(.horizontal, SignMetrics.horizontalInset)
                    .padding(.bottom, 8)
                    .background(theme.background.color)
            }
        }
        .alert("sessionSetup.replace.title", isPresented: $showReplaceConfirmation) {
            Button("sessionSetup.replace.keep", role: .cancel) {}
            Button("sessionSetup.replace.start", role: .destructive) { start(replaceExisting: true) }
        } message: {
            Text("sessionSetup.replace.message")
        }
        .onAppear { if selectedCount == nil { selectedCount = setup.countOptions.defaultCount } }
    }

    private var scopeTitle: LocalizedStringKey {
        switch setup.mode {
        case .review: "sessionSetup.review"
        case .personal: "sessionSetup.personal"
        case .general:
            if let category = setup.category {
                switch category {
                case .transport: "category.transport"
                case .restrooms: "category.restrooms"
                case .safety: "category.safety"
                case .medical: "category.medical"
                case .amenities: "category.amenities"
                case .restaurants: "category.restaurants"
                case .cafes: "category.cafes"
                case .shopping: "category.shopping"
                case .sights: "category.sights"
                case .stay: "category.stay"
                }
            } else {
                switch setup.focus {
                case .mustKnow: "focus.mustKnow"
                case .exploreMore: "focus.exploreMore"
                case .allSigns, .none: "focus.allSigns"
                }
            }
        }
    }

    private func countText(_ count: Int, key: String) -> String {
        AppLocalization.count(count, key: key, locale: locale)
    }

    private func start(replaceExisting: Bool) {
        guard let selectedCount, !isStarting else { return }
        isStarting = true
        errorKey = nil
        Task {
            defer { isStarting = false }
            do {
                let result = try await startSession.execute(
                    setup: setup, count: selectedCount, replaceExisting: replaceExisting
                )
                switch result {
                case .requiresConfirmation: showReplaceConfirmation = true
                case .started(let session): onStarted(session)
                }
            } catch SessionSetupError.selectionUnavailable {
                errorKey = "sessionSetup.error.changed"
            } catch {
                errorKey = "sessionSetup.error.save"
            }
        }
    }
}
