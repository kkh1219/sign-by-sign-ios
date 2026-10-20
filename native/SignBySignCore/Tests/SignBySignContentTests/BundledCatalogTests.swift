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
    let expectedKorean = [
        "출구", "포장 가능", "약국", "출입 금지", "할인", "체크인", "환승", "영업중",
        "화장실", "금연구역", "미끄럼 주의", "계산대", "프런트", "환전", "한복 대여",
        "매표소", "전통차", "칼국수", "어시장", "해수욕장", "버스 정류장"
    ]
    #expect(cards.map(\.korean) == expectedKorean)
    let categoryCounts = Dictionary(grouping: cards, by: \.category).mapValues(\.count)
    #expect(categoryCounts[.transport] == 3)
    #expect(categoryCounts[.restrooms] == 1)
    #expect(categoryCounts[.safety] == 3)
    #expect(categoryCounts[.health] == 1)
    #expect(categoryCounts[.restaurants] == 2)
    #expect(categoryCounts[.cafes] == 2)
    #expect(categoryCounts[.shopping] == 4)
    #expect(categoryCounts[.sights] == 3)
    #expect(categoryCounts[.stay] == 2)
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

@Test func typecastClipsAreNonemptyMP3sAndOnlyNoSmokingUsesTTS() async throws {
    let repository = BundledCatalogRepository.bundled()
    let cards = try await repository.loadBundledCards()
    for card in cards {
        switch card.audio {
        case .bundled(let path):
            let url = try #require(repository.resourceURL(for: path))
            let data = try Data(contentsOf: url)
            #expect(data.count > 2_000)
            #expect(data.starts(with: Data("ID3".utf8)) ||
                    (data.count > 2 && data[0] == 0xFF && data[1] & 0xE0 == 0xE0))
        case .synthesizedKorean:
            #expect(card.id == "nosmoking")
        }
    }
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
        #expect(try UIStringCatalogValidator.validate(at: appStringCatalogURL()) == 215)
}

private func appStringCatalogURL() -> URL {
    URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("SignBySign/Localizable.xcstrings")
}

@Test func mismatchedPhotoFilenameIsRejectedEvenWhenAllAssetsExist() async throws {
    let source = BundledCatalogRepository.bundled().resourcesURL
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent("signbysign-content-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.copyItem(at: source, to: temp)
    defer { try? FileManager.default.removeItem(at: temp) }
    let url = temp.appendingPathComponent("cards.json")
    var root = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    var cards = try #require(root["cards"] as? [[String: Any]])
    cards[1]["photo"] = "exit.jpg"
    root["cards"] = cards
    try JSONSerialization.data(withJSONObject: root).write(to: url)

    await #expect(throws: CatalogError.assetIDMismatch("takeout")) {
        try await BundledCatalogRepository(resourcesURL: temp).loadBundledCards()
    }
}

@Test func futureManifestVersionIsIdentifiedBeforeItsCardsAreDecoded() async throws {
    let source = BundledCatalogRepository.bundled().resourcesURL
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent("signbysign-content-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.copyItem(at: source, to: temp)
    defer { try? FileManager.default.removeItem(at: temp) }
    try Data(#"{"schemaVersion":99,"cards":{}}"#.utf8).write(to: temp.appendingPathComponent("cards.json"))

    await #expect(throws: CatalogError.unsupportedSchema(99)) {
        try await BundledCatalogRepository(resourcesURL: temp).loadBundledCards()
    }
}

@Test func deletingAWholeUIStringKeyFailsValidation() throws {
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent("signbysign-ui-\(UUID().uuidString).xcstrings")
    defer { try? FileManager.default.removeItem(at: temp) }
    var root = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: appStringCatalogURL())) as? [String: Any])
    var strings = try #require(root["strings"] as? [String: Any])
    strings.removeValue(forKey: "launch.tagline")
    root["strings"] = strings
    try JSONSerialization.data(withJSONObject: root).write(to: temp)

    #expect(throws: UIStringCatalogError.missingKey("launch.tagline")) {
        try UIStringCatalogValidator.validate(at: temp)
    }
}
