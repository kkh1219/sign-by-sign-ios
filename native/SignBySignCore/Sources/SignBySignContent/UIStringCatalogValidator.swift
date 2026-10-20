import Foundation

public enum UIStringCatalogError: Error, Equatable, Sendable {
    case invalidFile
    case missingTranslation(String, String)
    case emptyTranslation(String, String)
    case placeholderMismatch(String)
}

public enum UIStringCatalogValidator {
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
