import Foundation
import Testing
import SignBySignCore
@testable import SignBySignContent

@Test func bundledCatalogMatchesPrototypeIDsAndOrder() async throws {
    let cards = try await BundledCatalogRepository.bundled().loadBundledCards()
    let expected = [
        "exit", "takeout", "pharmacy", "noentry", "sale", "checkin", "transfer", "open",
        "restroom", "nosmoking", "slippery", "checkout", "frontdesk", "moneyexchange",
        "hanbokrental", "ticket", "traditionaltea", "noodles", "fishmarket", "beach", "busstop"
    ]
    #expect(cards.map(\.id) == expected)
    #expect(cards.map(\.ordinal) == Array(1...21).map(Optional.some))
    #expect(cards.filter { $0.category.group == .mustKnow }.count == 8)
    #expect(cards.filter { $0.category.group == .exploreMore }.count == 13)
}

@Test func everyCardHasIndependentEnglishAndJapaneseContent() async throws {
    let cards = try await BundledCatalogRepository.bundled().loadBundledCards()
    for card in cards {
        #expect(card.source == .bundled)
        #expect(!card.korean.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        for language in AppLanguage.allCases {
            let content = try #require(card.meaning(for: language))
            #expect(content.status == .curated)
            #expect(!content.meaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!content.context.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!(card.place(for: language) ?? "").isEmpty)
        }
    }
    #expect(cards.first { $0.id == "takeout" }?.meaning(for: .ja)?.meaning == "持ち帰りできます")
}

@Test func everyBundledPhotoAndAudioReferenceResolves() async throws {
    let repository = BundledCatalogRepository.bundled()
    let cards = try await repository.loadBundledCards()
    var photoCount = 0
    var audioCount = 0
    for card in cards {
        guard case let .bundled(photo) = card.photo else {
            Issue.record("Expected bundled photo for \(card.id)")
            continue
        }
        #expect(repository.resourceURL(for: photo) != nil)
        photoCount += 1
        switch card.audio {
        case let .bundled(audio):
            #expect(repository.resourceURL(for: audio) != nil)
            audioCount += 1
        case .synthesizedKorean:
            #expect(card.id == "nosmoking")
        }
    }
    #expect(photoCount == 21)
    #expect(audioCount == 20)
}

@Test func brokenContentIsReportedInsteadOfSilentlySkipped() async throws {
    let source = BundledCatalogRepository.bundled().resourcesURL
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent("signbysign-content-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.copyItem(at: source, to: temp)
    defer { try? FileManager.default.removeItem(at: temp) }
    let japanese = temp.appendingPathComponent("ja.json")
    var root = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: japanese)) as? [String: Any])
    var localized = try #require(root["cards"] as? [String: Any])
    localized.removeValue(forKey: "exit")
    root["cards"] = localized
    try JSONSerialization.data(withJSONObject: root).write(to: japanese)

    await #expect(throws: CatalogError.missingLocalization("exit", .ja)) {
        try await BundledCatalogRepository(resourcesURL: temp).loadBundledCards()
    }
}

@Test func missingImageIsDetectedByCatalogValidation() async throws {
    let source = BundledCatalogRepository.bundled().resourcesURL
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent("signbysign-content-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.copyItem(at: source, to: temp)
    defer { try? FileManager.default.removeItem(at: temp) }
    try FileManager.default.removeItem(at: temp.appendingPathComponent("signs/exit.jpg"))

    await #expect(throws: CatalogError.missingAsset("signs/exit.jpg")) {
        try await BundledCatalogRepository(resourcesURL: temp).loadBundledCards()
    }
}

@Test func appStringCatalogHasEnglishAndJapaneseWithoutEmptyValues() throws {
    let native = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    let url = native.appendingPathComponent("SignBySign/Localizable.xcstrings")
    #expect(try UIStringCatalogValidator.validate(at: url) >= 30)
}
