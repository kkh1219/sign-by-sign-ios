import Foundation
import SignBySignCore

public actor UserDefaultsPreferencesRepository: PreferencesRepository {
    public static let storageKey = "signbysign.preferences.v1"
    private static let currentSchemaVersion = 1

    private let defaults: UserDefaults
    private let preferredLanguageTags: @Sendable () -> [String]

    public init(preferredLanguageTags: @escaping @Sendable () -> [String] = { Locale.preferredLanguages }) {
        self.defaults = .standard
        self.preferredLanguageTags = preferredLanguageTags
    }

    public init(
        suiteName: String,
        preferredLanguageTags: @escaping @Sendable () -> [String] = { Locale.preferredLanguages }
    ) throws {
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            throw PersistenceError.storageUnavailable
        }
        self.defaults = defaults
        self.preferredLanguageTags = preferredLanguageTags
    }

    public func load() throws -> AppPreferences {
        guard let object = defaults.object(forKey: Self.storageKey) else {
            return AppPreferences(language: Self.initialLanguage(from: preferredLanguageTags()))
        }
        guard let data = object as? Data else { throw PersistenceError.corruptPreferences }
        let header: EnvelopeHeader
        do {
            header = try JSONDecoder().decode(EnvelopeHeader.self, from: data)
        } catch {
            throw PersistenceError.corruptPreferences
        }
        guard header.schemaVersion == Self.currentSchemaVersion else {
            throw PersistenceError.unsupportedSchema(header.schemaVersion)
        }
        do {
            return try JSONDecoder().decode(Envelope.self, from: data).preferences
        } catch {
            throw PersistenceError.corruptPreferences
        }
    }

    public func replace(with preferences: AppPreferences) throws {
        // Refuse writes over data this version cannot safely interpret.
        _ = try load()
        let data = try JSONEncoder().encode(
            Envelope(schemaVersion: Self.currentSchemaVersion, preferences: preferences)
        )
        defaults.set(data, forKey: Self.storageKey)
    }

    private static func initialLanguage(from tags: [String]) -> AppLanguage {
        for tag in tags {
            let primary = tag.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first
            if primary == "en" { return .en }
            if primary == "ja" { return .ja }
        }
        return .en
    }

    private struct Envelope: Codable {
        let schemaVersion: Int
        let preferences: AppPreferences
    }

    private struct EnvelopeHeader: Decodable { let schemaVersion: Int }
}
