import Foundation
import SignBySignCore

public enum CatalogError: Error, Equatable, Sendable {
    case missingResource(String)
    case invalidManifest
    case unsupportedSchema(Int)
    case invalidCard(String)
    case duplicateCardID(String)
    case missingLocalization(String, AppLanguage)
    case unexpectedLocalization(String, AppLanguage)
    case missingAsset(String)
    case assetIDMismatch(String)
    case invalidAssetCount
}

public struct BundledCatalogRepository: CatalogRepository, Sendable {
    public let resourcesURL: URL

    public init(resourcesURL: URL) { self.resourcesURL = resourcesURL }

    public static func bundled() -> BundledCatalogRepository {
        BundledCatalogRepository(resourcesURL: Bundle.module.bundleURL.appendingPathComponent("Resources", isDirectory: true))
    }

    public func resourceURL(for relativePath: String) -> URL? {
        let parts = relativePath.split(separator: "/")
        guard parts.count >= 2, parts.allSatisfy({ $0 != "." && $0 != ".." && !$0.isEmpty }) else {
            return nil
        }
        let url = resourcesURL.appendingPathComponent(relativePath)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public func loadBundledCards() async throws -> [SignCard] {
        let manifestData = try read("cards.json")
        let header: ManifestHeader = try decode(manifestData)
        guard header.schemaVersion == 1 else {
            throw CatalogError.unsupportedSchema(header.schemaVersion)
        }
        let manifest: CardManifest = try decode(manifestData)
        guard !manifest.cards.isEmpty else { throw CatalogError.invalidManifest }

        let localized: [AppLanguage: LocalizedCatalog] = try Dictionary(
            uniqueKeysWithValues: AppLanguage.allCases.map { language in
                let catalog: LocalizedCatalog = try decode("\(language.rawValue).json")
                guard catalog.languageTag == language.rawValue else { throw CatalogError.invalidManifest }
                return (language, catalog)
            }
        )
        let ids = manifest.cards.map(\.id)
        guard Set(ids).count == ids.count else {
            let duplicate = ids.first { id in ids.filter { $0 == id }.count > 1 } ?? ""
            throw CatalogError.duplicateCardID(duplicate)
        }
        let expectedIDs = Set(ids)
        for language in AppLanguage.allCases {
            let actualIDs = Set(localized[language]!.cards.keys)
            if let missing = expectedIDs.subtracting(actualIDs).sorted().first {
                throw CatalogError.missingLocalization(missing, language)
            }
            if let extra = actualIDs.subtracting(expectedIDs).sorted().first {
                throw CatalogError.unexpectedLocalization(extra, language)
            }
        }

        let cards = try manifest.cards.map { entry -> SignCard in
            guard !entry.id.isEmpty,
                  !entry.korean.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  let category = SignCategory(rawValue: entry.categoryID),
                  entry.ordinal > 0,
                  entry.photoFocus.map({ (1...3).contains($0.scale) &&
                      (0...1).contains($0.x) && (0...1).contains($0.y) }) ?? true,
                  isSafeFilename(entry.photo, extension: "jpg") else {
                throw CatalogError.invalidCard(entry.id)
            }
            let expectedPhoto = entry.id == "nosmoking" ? "nosmoking-v2.jpg" : "\(entry.id).jpg"
            guard entry.photo == expectedPhoto else { throw CatalogError.assetIDMismatch(entry.id) }
            let photoPath = "signs/\(entry.photo)"
            guard resourceURL(for: photoPath) != nil else { throw CatalogError.missingAsset(photoPath) }
            let audio: AudioReference
            if let audioFile = entry.audio {
                guard isSafeFilename(audioFile, extension: "mp3") else {
                    throw CatalogError.invalidCard(entry.id)
                }
                guard entry.id != "nosmoking", audioFile == "\(entry.id).mp3" else {
                    throw CatalogError.assetIDMismatch(entry.id)
                }
                let audioPath = "audio/typecast/\(audioFile)"
                guard resourceURL(for: audioPath) != nil else { throw CatalogError.missingAsset(audioPath) }
                audio = .bundled(audioPath)
            } else {
                audio = .synthesizedKorean
            }

            var meanings: [AppLanguage: LocalizedMeaning] = [:]
            var places: [AppLanguage: String] = [:]
            for language in AppLanguage.allCases {
                guard let content = localized[language]?.cards[entry.id],
                      !content.meaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      !content.context.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      !content.place.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    throw CatalogError.missingLocalization(entry.id, language)
                }
                meanings[language] = LocalizedMeaning(
                    meaning: content.meaning, context: content.context, status: .curated
                )
                places[language] = content.place
            }
            return SignCard(
                id: entry.id, korean: entry.korean, category: category,
                photo: .bundled(photoPath), audio: audio, meanings: meanings,
                source: .bundled, ordinal: entry.ordinal, places: places,
                photoFocus: entry.photoFocus
            )
        }
        guard cards.map(\.ordinal) == Array(1...cards.count).map(Optional.some) else {
            throw CatalogError.invalidManifest
        }
        let photos = try countFiles(in: "signs", extension: "jpg")
        let audios = try countFiles(in: "audio/typecast", extension: "mp3")
        let bundledAudioCount = cards.filter {
            if case .bundled = $0.audio { return true }
            return false
        }.count
        guard photos == cards.count, audios == bundledAudioCount else {
            throw CatalogError.invalidAssetCount
        }
        return cards
    }

    private func decode<T: Decodable>(_ name: String) throws -> T {
        try decode(read(name))
    }

    private func read(_ name: String) throws -> Data {
        let url = resourcesURL.appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw CatalogError.missingResource(name)
        }
        do {
            return try Data(contentsOf: url)
        } catch {
            throw CatalogError.invalidManifest
        }
    }

    private func decode<T: Decodable>(_ data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw CatalogError.invalidManifest
        }
    }

    private func countFiles(in directory: String, extension fileExtension: String) throws -> Int {
        let url = resourcesURL.appendingPathComponent(directory, isDirectory: true)
        let files = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
        return files.filter { $0.pathExtension.lowercased() == fileExtension }.count
    }

    private func isSafeFilename(_ name: String, extension fileExtension: String) -> Bool {
        name == URL(fileURLWithPath: name).lastPathComponent &&
        !name.hasPrefix(".") &&
        !name.contains("\\") &&
        URL(fileURLWithPath: name).pathExtension.lowercased() == fileExtension
    }
}

private struct ManifestHeader: Decodable { let schemaVersion: Int }

private struct CardManifest: Decodable {
    let schemaVersion: Int
    let cards: [CardEntry]
}

private struct CardEntry: Decodable {
    let id: String
    let categoryID: String
    let korean: String
    let photo: String
    let photoFocus: PhotoFocus?
    let audio: String?
    let ordinal: Int
}

private struct LocalizedCatalog: Decodable {
    let languageTag: String
    let cards: [String: LocalizedCardEntry]
}

private struct LocalizedCardEntry: Decodable {
    let meaning: String
    let context: String
    let place: String
}
