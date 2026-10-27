import Foundation
import Testing
import SignBySignCore
@testable import SignBySignContent

@Test func curatedPhotoCollectionLoadsAll145Cards() async throws {
    let cards = try await BundledCatalogRepository.bundled().loadBundledCards()
    #expect(cards.count == 145)
    #expect(Set(cards.map(\.id)).count == 145)
    #expect(cards.map(\.ordinal) == Array(1...145).map(Optional.some))
    #expect(cards.contains { $0.korean == "케이블카" })
    #expect(!cards.contains { $0.korean == "매표창구" })
}

@Test func bundledCatalogMatchesPrototypeIDsAndOrder() async throws {
    let cards = try await BundledCatalogRepository.bundled().loadBundledCards()
    let expected = [
        "exit", "takeout", "pharmacy", "noentry", "sale", "checkin", "transfer", "open",
        "restroom", "nosmoking", "slippery", "checkout", "frontdesk", "moneyexchange",
        "hanbokrental", "ticket", "traditionaltea", "noodles", "fishmarket", "beach", "busstop"
    ]
    #expect(Array(cards.prefix(expected.count)).map(\.id) == expected)
    #expect(cards.map(\.ordinal) == Array(1...145).map(Optional.some))
    #expect(cards.filter { $0.category.group == .mustKnow }.count == 51)
    #expect(cards.filter { $0.category.group == .exploreMore }.count == 94)
    let expectedKorean = [
        "출구", "포장 가능", "약국", "출입 금지", "할인", "체크인", "환승", "영업중",
        "화장실", "금연구역", "미끄럼 주의", "계산대", "프런트", "환전", "한복 대여",
        "매표소", "전통차", "칼국수", "어시장", "해수욕장", "버스 정류장"
    ]
    #expect(Array(cards.prefix(expectedKorean.count)).map(\.korean) == expectedKorean)
    let categoryCounts = Dictionary(grouping: cards, by: \.category).mapValues(\.count)
    #expect(categoryCounts[.transport] == 23)
    #expect(categoryCounts[.restrooms] == 2)
    #expect(categoryCounts[.safety] == 22)
    #expect(categoryCounts[.medical] == 4)
    #expect(Set(cards.filter { $0.category == .medical }.map(\.id)) ==
            Set(["pharmacy", "emergency-room", "clinic", "aed"]))
    #expect(categoryCounts[.amenities] == 15)
    #expect(categoryCounts[.restaurants] == 23)
    #expect(categoryCounts[.cafes] == 5)
    #expect(categoryCounts[.shopping] == 25)
    #expect(categoryCounts[.sights] == 24)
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

@Test func allBundledExplanationsLoadOfflineInBothLanguages() async throws {
    let catalog = BundledCatalogRepository.bundled()
    let cards = try await catalog.loadBundledCards()
    let learning = OfflineLearningRepository()
    for language in AppLanguage.allCases {
        let loader = LoadExplanation(catalog: catalog, learning: learning,
                                     preferences: OfflineLanguagePreferences(language: language))
        for card in cards {
            let explanation = try await loader.execute(mode: .readOnly(card.id))
            #expect(explanation.card.id == card.id)
            #expect(explanation.language == language)
            #expect(explanation.meaning?.status == .curated)
            #expect(explanation.meaning?.meaning == card.meanings[language]?.meaning)
            #expect(explanation.place == card.places?[language])
        }
    }
}

@Test func ambiguousSignMeaningsNameTheTravelerAction() async throws {
    let cards = try await BundledCatalogRepository.bundled().loadBundledCards()
    let byID = Dictionary(uniqueKeysWithValues: cards.map { ($0.id, $0) })
    #expect(byID["open"]?.meaning(for: .en)?.meaning == "Open for business")
    #expect(byID["beach"]?.meaning(for: .en)?.meaning == "Swimming beach")
    #expect(byID["noentry"]?.meaning(for: .ja)?.meaning == "立入禁止")
    #expect(byID["takeout"]?.meaning(for: .ja)?.meaning == "持ち帰りできます")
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
            #expect(card.id == "nosmoking" || (card.ordinal ?? 0) > 21)
        }
    }
    #expect(photoCount == 145)
    #expect(audioCount == 20)
}

@Test func checkinPhotoUsesAReadableCardFocusWithoutChangingItsOriginalPhoto() async throws {
    let cards = try await BundledCatalogRepository.bundled().loadBundledCards()
    let checkin = try #require(cards.first { $0.id == "checkin" })
    #expect(checkin.photoFocus == PhotoFocus(scale: 2.4, x: 0.6, y: 0.38))
    #expect(cards.filter { $0.id != "checkin" }.allSatisfy { $0.photoFocus == nil })
    #expect(checkin.photo == .bundled("signs/checkin.jpg"))
}

@Test func invalidPhotoFocusIsRejectedBeforeItCanHideAStudySign() async throws {
    let source = BundledCatalogRepository.bundled().resourcesURL
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent(
        "signbysign-content-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.copyItem(at: source, to: temp)
    defer { try? FileManager.default.removeItem(at: temp) }
    let url = temp.appendingPathComponent("cards.json")
    var root = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    var cards = try #require(root["cards"] as? [[String: Any]])
    cards[5]["photoFocus"] = ["scale": 9, "x": 0.6, "y": 0.38]
    root["cards"] = cards
    try JSONSerialization.data(withJSONObject: root).write(to: url)

    await #expect(throws: CatalogError.invalidCard("checkin")) {
        try await BundledCatalogRepository(resourcesURL: temp).loadBundledCards()
    }
}

@Test func typecastClipsAreNonemptyMP3sAndNewCardsUseKoreanTTS() async throws {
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
            #expect(card.id == "nosmoking" || (card.ordinal ?? 0) > 21)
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
    #expect(try UIStringCatalogValidator.validate(at: appStringCatalogURL()) >= 231)
}

@Test func everyLiteralUIStringKeyUsedByViewsExistsInBothLanguages() throws {
    let appDirectory = appStringCatalogURL().deletingLastPathComponent()
    let files = try FileManager.default.contentsOfDirectory(at: appDirectory,
                                                            includingPropertiesForKeys: nil)
        .filter { $0.pathExtension == "swift" && $0.lastPathComponent != "DesignSystemPreview.swift" }
    let pattern = #"(?:Text|Button|SignPrimaryButton|SignSecondaryButton|TextField|Label|LocalizedStringKey|AppLocalization\.string|\.alert|\.confirmationDialog|\.navigationTitle)\(\s*"([a-zA-Z]+\.[A-Za-z0-9.]+)"|key:\s*"([a-zA-Z]+\.[A-Za-z0-9.]+)""#
    let regex = try NSRegularExpression(pattern: pattern)
    let catalog = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: appStringCatalogURL())) as? [String: Any])
    let strings = try #require(catalog["strings"] as? [String: Any])
    var referencedKeys: Set<String> = []
    for file in files {
        let source = try String(contentsOf: file)
        let range = NSRange(source.startIndex..<source.endIndex, in: source)
        for match in regex.matches(in: source, range: range) {
            let captured = match.range(at: 1).location == NSNotFound ? 2 : 1
            let keyRange = try #require(Range(match.range(at: captured), in: source))
            let key = String(source[keyRange])
            referencedKeys.insert(key)
            #expect(strings[key] != nil, "\(file.lastPathComponent) references missing key \(key)")
        }
    }
    #expect(referencedKeys.contains("settings.version"))
    #expect(referencedKeys.contains("study.signPosition"))
    #expect(referencedKeys.contains("home.allCategories"))
}

@Test func signCountersReadNaturallyAtZeroOneAndTwentyOne() throws {
    let root = try #require(JSONSerialization.jsonObject(
        with: Data(contentsOf: appStringCatalogURL())) as? [String: Any])
    let entries = try #require(root["strings"] as? [String: Any])
    func formatted(_ key: String, language: String, count: Int) throws -> String {
        let selectedKey = count == 1 ? "\(key).one" : key
        let entry = try #require(entries[selectedKey] as? [String: Any])
        let localizations = try #require(entry["localizations"] as? [String: Any])
        let localized = try #require(localizations[language] as? [String: Any])
        let unit = try #require(localized["stringUnit"] as? [String: Any])
        let format = try #require(unit["value"] as? String)
        return String(format: format, locale: Locale(identifier: language), Int64(count))
    }
    #expect(try formatted("mySigns.count", language: "en", count: 0) == "0 signs collected")
    #expect(try formatted("mySigns.count", language: "en", count: 1) == "1 sign collected")
    #expect(try formatted("mySigns.count", language: "en", count: 21) == "21 signs collected")
    #expect(try formatted("sessionSetup.all", language: "en", count: 1) == "All available (1 sign)")
    #expect(try formatted("mySigns.count", language: "ja", count: 1) == "集めた看板 1 枚")
    #expect(try formatted("mySigns.count", language: "ja", count: 21) == "集めた看板 21 枚")
}

private actor OfflineLearningRepository: LearningRepository {
    func load() -> LearningSnapshot { LearningSnapshot() }
    func replace(with snapshot: LearningSnapshot) {}
}

private struct OfflineLanguagePreferences: PreferencesRepository {
    let language: AppLanguage
    func load() -> AppPreferences { AppPreferences(language: language) }
    func replace(with preferences: AppPreferences) {}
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
