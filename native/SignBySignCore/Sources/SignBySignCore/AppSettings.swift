import Foundation

public struct LoadAppSettings: Sendable {
    private let preferences: any PreferencesRepository
    public init(preferences: any PreferencesRepository) { self.preferences = preferences }
    public func execute() async throws -> AppPreferences { try await preferences.load() }
}

public enum SettingsChangeError: Error, Equatable, Sendable { case busy }

public actor ChangeAppSettings {
    private let preferences: any PreferencesRepository
    private var isSaving = false

    public init(preferences: any PreferencesRepository) { self.preferences = preferences }

    public func setLanguage(_ language: AppLanguage) async throws -> AppPreferences {
        try await change { $0.language = language }
    }

    public func setAppearance(_ appearance: Appearance) async throws -> AppPreferences {
        try await change { $0.appearance = appearance }
    }

    public func setPalette(_ palette: ThemePalette) async throws -> AppPreferences {
        try await change { $0.palette = palette }
    }

    public func setAutoPlay(_ autoPlay: Bool) async throws -> AppPreferences {
        try await change { $0.autoPlay = autoPlay }
    }

    private func change(_ update: (inout AppPreferences) -> Void) async throws -> AppPreferences {
        guard !isSaving else { throw SettingsChangeError.busy }
        isSaving = true
        defer { isSaving = false }
        var value = try await preferences.load()
        let original = value
        update(&value)
        guard value != original else { return value }
        try await preferences.replace(with: value)
        return value
    }
}

public actor ResetLearningHistory {
    private let learning: any LearningRepository
    private var isSaving = false

    public init(learning: any LearningRepository) { self.learning = learning }

    public func execute() async throws {
        guard !isSaving else { throw SettingsChangeError.busy }
        isSaving = true
        defer { isSaving = false }
        var snapshot = try await learning.load()
        snapshot.progress = [:]
        snapshot.activeSession = nil
        snapshot.lastSummary = nil
        try await learning.replace(with: snapshot)
    }
}
