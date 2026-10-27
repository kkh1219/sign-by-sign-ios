import Foundation

public enum UIStringCatalogError: Error, Equatable, Sendable {
    case invalidFile
    case missingKey(String)
    case missingTranslation(String, String)
    case emptyTranslation(String, String)
    case placeholderMismatch(String)
}

public enum UIStringCatalogValidator {
    public static let requiredKeys: Set<String> = [
        "brand.title", "launch.tagline", "launch.continue",
        "launch.error.corruptSnapshot", "launch.error.corruptPreferences",
        "launch.error.unsupportedSchema", "launch.error.generic", "common.retry",
        "tab.learn", "tab.capture", "tab.mySigns", "tab.review", "tab.settings",
        "home.headline", "home.subtitle", "home.practice", "home.signsCount",
        "focus.mustKnow", "focus.exploreMore", "focus.allSigns",
        "category.transport", "category.restrooms", "category.safety", "category.medical",
        "category.amenities",
        "category.restaurants", "category.cafes", "category.shopping", "category.sights",
        "category.stay", "study.review", "study.listen", "study.zoom", "study.known",
        "study.next", "study.finish", "settings.language", "settings.theme",
        "settings.palette", "settings.palette.pink", "settings.palette.mint",
        "settings.palette.lemon", "settings.palette.sky",
        "settings.autoPlay"
    ]

    public static func validate(at url: URL) throws -> Int {
        let catalog: Catalog
        do {
            catalog = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: url))
        } catch {
            throw UIStringCatalogError.invalidFile
        }
        guard catalog.sourceLanguage == "en", catalog.version == "1.0", !catalog.strings.isEmpty else {
            throw UIStringCatalogError.invalidFile
        }
        if let missing = requiredKeys.subtracting(catalog.strings.keys).sorted().first {
            throw UIStringCatalogError.missingKey(missing)
        }
        for (key, entry) in catalog.strings {
            guard !key.isEmpty else { throw UIStringCatalogError.invalidFile }
            var placeholders: [[String]] = []
            for language in ["en", "ja"] {
                guard let unit = entry.localizations[language]?.stringUnit else {
                    throw UIStringCatalogError.missingTranslation(key, language)
                }
                guard unit.state == "translated",
                      !unit.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    throw UIStringCatalogError.emptyTranslation(key, language)
                }
                placeholders.append(extractPlaceholders(unit.value))
            }
            guard placeholders[0] == placeholders[1] else {
                throw UIStringCatalogError.placeholderMismatch(key)
            }
        }
        return catalog.strings.count
    }

    private static func extractPlaceholders(_ value: String) -> [String] {
        let regex = try! NSRegularExpression(pattern: "%(?:[0-9]+\\$)?(?:lld|ld|d|@|s)")
        let range = NSRange(value.startIndex..<value.endIndex, in: value)
        return regex.matches(in: value, range: range).compactMap { match in
            Range(match.range, in: value).map { String(value[$0]) }
        }.sorted()
    }

    private struct Catalog: Decodable {
        let sourceLanguage: String
        let strings: [String: Entry]
        let version: String
    }
    private struct Entry: Decodable { let localizations: [String: Localization] }
    private struct Localization: Decodable { let stringUnit: Unit? }
    private struct Unit: Decodable { let state: String; let value: String }
}
