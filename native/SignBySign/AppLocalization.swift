import Foundation

enum AppLocalization {
    static func string(_ key: String, locale: Locale) -> String {
        let language = locale.identifier.split(whereSeparator: { $0 == "-" || $0 == "_" }).first
            .map(String.init) ?? "en"
        guard let path = Bundle.main.path(forResource: language, ofType: "lproj"),
              let bundle = Bundle(path: path) else { return NSLocalizedString(key, comment: "") }
        return bundle.localizedString(forKey: key, value: nil, table: nil)
    }

    static func count(_ value: Int, key: String, locale: Locale) -> String {
        let oneKey = "\(key).one"
        let singular = string(oneKey, locale: locale)
        let format = value == 1 && singular != oneKey ? singular : string(key, locale: locale)
        return String(format: format, locale: locale, Int64(value))
    }

    static func position(_ position: Int, total: Int, key: String, locale: Locale) -> String {
        let oneKey = "\(key).one"
        let singular = string(oneKey, locale: locale)
        let format = total == 1 && singular != oneKey ? singular : string(key, locale: locale)
        return String(format: format, locale: locale,
               Int64(position), Int64(total))
    }
}
