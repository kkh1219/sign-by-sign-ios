import SwiftUI
import SignBySignCore
import SignBySignDesignSystem

struct SettingsView: View {
    @Environment(\.locale) private var locale
    let theme: SignTheme
    let loadSettings: LoadAppSettings
    let changeSettings: ChangeAppSettings
    let resetHistory: ResetLearningHistory
    let onSettingsChanged: (AppPreferences) -> Void
    let onHistoryReset: () -> Void

    @State private var settings: AppPreferences?
    @State private var isSaving = false
    @State private var errorKey: String?
    @State private var didReset = false
    @State private var showResetConfirmation = false
    @State private var showPrivacy = false
    @State private var reloadID = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("tab.settings")
                    .font(SignType.title)
                    .accessibilityIdentifier("settings.title")
                if let settings {
                    section("settings.language") {
                        HStack(spacing: 10) {
                            choice("English", selected: settings.language == .en,
                                   id: "settings.language.en") { save { try await changeSettings.setLanguage(.en) } }
                            choice("日本語", selected: settings.language == .ja,
                                   id: "settings.language.ja") { save { try await changeSettings.setLanguage(.ja) } }
                        }
                    }
                    section("settings.theme") {
                        HStack(spacing: 10) {
                            choice("settings.day", selected: settings.appearance == .light,
                                   id: "settings.theme.day") {
                                save { try await changeSettings.setAppearance(.light) }
                            }
                            choice("settings.night", selected: settings.appearance == .dark,
                                   id: "settings.theme.night") {
                                save { try await changeSettings.setAppearance(.dark) }
                            }
                        }
                    }
                    section("settings.palette") {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            paletteChoice("settings.palette.pink", palette: .pink)
                            paletteChoice("settings.palette.mint", palette: .mint)
                            paletteChoice("settings.palette.lemon", palette: .lemon)
                            paletteChoice("settings.palette.sky", palette: .sky)
                        }
                    }
                    Toggle("settings.autoPlay", isOn: Binding(
                        get: { self.settings?.autoPlay ?? false },
                        set: { enabled in save { try await changeSettings.setAutoPlay(enabled) } }
                    ))
                    .tint(theme.progressStart.color)
                    .disabled(isSaving)
                    .accessibilityIdentifier("settings.autoPlay")
                    Text("settings.onDevice")
                        .font(SignType.body)
                        .foregroundStyle(theme.muted.color)
                    Button("settings.privacy") { showPrivacy = true }
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("settings.privacy")
                    Button("settings.reset") { showResetConfirmation = true }
                        .foregroundStyle(theme.reviewIcon.color)
                        .frame(minHeight: 44)
                        .disabled(isSaving)
                        .accessibilityIdentifier("settings.reset")
                    Text("\(AppLocalization.string("settings.version", locale: locale)) \(appVersion)")
                        .font(SignType.caption)
                        .foregroundStyle(theme.muted.color)
                } else if errorKey == nil {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 24)
                }
                if let errorKey {
                    Text(LocalizedStringKey(errorKey))
                        .foregroundStyle(theme.reviewIcon.color)
                        .accessibilityIdentifier("settings.error")
                    if settings == nil {
                        SignSecondaryButton("common.retry", theme: theme) { reloadID += 1 }
                    }
                }
                if didReset {
                    Text("settings.resetDone")
                        .foregroundStyle(theme.progressStart.color)
                        .accessibilityIdentifier("settings.resetDone")
                }
            }
            .padding(.horizontal, SignMetrics.horizontalInset)
            .padding(.top, 22)
            .padding(.bottom, 30)
        }
        .task(id: reloadID) {
            do { settings = try await loadSettings.execute(); errorKey = nil }
            catch { errorKey = "settings.loadError" }
        }
        .alert("settings.resetConfirmTitle", isPresented: $showResetConfirmation) {
            Button("common.cancel", role: .cancel) {}
            Button("settings.resetConfirm", role: .destructive) { reset() }
        } message: {
            Text("settings.resetConfirmBody")
        }
        .sheet(isPresented: $showPrivacy) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("settings.privacyBody")
                            .font(SignType.body)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("settings.privacyAnalysis")
                            .font(SignType.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(24)
                }
                .navigationTitle(Text("settings.privacy"))
                .toolbar { ToolbarItem(placement: .confirmationAction) {
                    Button("common.close") { showPrivacy = false }
                } }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private func section<Content: View>(_ title: LocalizedStringKey,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(SignType.heading)
            content()
        }
    }

    private func choice(_ title: LocalizedStringKey, selected: Bool, id: String,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(SignType.label)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(selected ? theme.selectedFill.color : theme.surface.color,
                            in: RoundedRectangle(cornerRadius: 15))
                .overlay(RoundedRectangle(cornerRadius: 15)
                    .strokeBorder(selected ? theme.selectedBorder.color : theme.cardBorder.color))
        }
        .buttonStyle(SignPressStyle())
        .disabled(isSaving)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func paletteChoice(_ title: LocalizedStringKey, palette: ThemePalette) -> some View {
        let selected = settings?.palette == palette
        let swatch = SignTheme(appearance: .light, palette: palette).primaryStart.color
        return Button {
            save { try await changeSettings.setPalette(palette) }
        } label: {
            HStack(spacing: 10) {
                Circle().fill(swatch).frame(width: 22, height: 22)
                Text(title).font(SignType.label)
                Spacer(minLength: 0)
                if selected { Image(systemName: "checkmark.circle.fill") }
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 52)
            .foregroundStyle(selected ? theme.selectedText.color : theme.ink.color)
            .background(selected ? theme.selectedFill.color : theme.surface.color,
                        in: RoundedRectangle(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15)
                .strokeBorder(selected ? theme.selectedBorder.color : theme.cardBorder.color))
        }
        .buttonStyle(SignPressStyle())
        .disabled(isSaving)
        .accessibilityIdentifier("settings.palette.\(palette.rawValue)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private func save(_ update: @escaping () async throws -> AppPreferences) {
        guard !isSaving else { return }
        isSaving = true
        errorKey = nil
        Task { @MainActor in
            defer { isSaving = false }
            do {
                let updated = try await update()
                settings = updated
                onSettingsChanged(updated)
            } catch { errorKey = "settings.saveError" }
        }
    }

    private func reset() {
        guard !isSaving else { return }
        isSaving = true
        errorKey = nil
        Task { @MainActor in
            defer { isSaving = false }
            do {
                try await resetHistory.execute()
                didReset = true
                onHistoryReset()
            } catch { errorKey = "settings.resetError" }
        }
    }
}
