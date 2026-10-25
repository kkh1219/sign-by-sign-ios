import Foundation
import XCTest
@testable import SignBySignCore

final class SavePersonalSignTests: XCTestCase {
    private let photoName = "00000000-0000-0000-0000-000000000123.jpg"
    private let cardUUID = UUID(uuidString: "00000000-0000-0000-0000-000000000456")!

    func testValidationRejectsMissingAndOversizedFieldsWithoutMovingPhoto() async {
        let photos = SavePhotoStore()
        let sut = makeUseCase(photos: photos, learning: SaveLearningStore())
        let invalid = [
            OfflineSignDraft(korean: "!!!", meaning: "Exit", category: .transport),
            OfflineSignDraft(korean: "출구", meaning: " ", category: .transport),
            OfflineSignDraft(korean: "출구", meaning: "Exit", category: nil),
            OfflineSignDraft(korean: String(repeating: "가", count: 81), meaning: "Exit", category: .transport),
            OfflineSignDraft(korean: "출구", meaning: String(repeating: "a", count: 121), category: .transport),
            OfflineSignDraft(korean: "출구", meaning: "Exit", category: .transport,
                             place: String(repeating: "a", count: 81)),
            OfflineSignDraft(korean: "출구", meaning: "Exit", category: .transport,
                             note: String(repeating: "a", count: 241))
        ]
        for input in invalid {
            do {
                _ = try await sut.execute(draft: PersonalPhotoDraft(fileName: photoName,
                                                                    previewData: Data([1])),
                                          input: input, language: .en, analysis: nil)
                XCTFail("Expected validation error")
            } catch { XCTAssertTrue(error is PersonalSignSaveError) }
        }
        let commits = await photos.commitCount()
        XCTAssertEqual(commits, 0)
    }

    func testSaveTrimsFieldsAndKeepsOtherLanguageAsAIDraft() async throws {
        let photos = SavePhotoStore()
        let learning = SaveLearningStore()
        let sut = makeUseCase(photos: photos, learning: learning)
        let result = SignAnalysisResult(
            requestID: UUID(), found: true, korean: "출구", category: .transport,
            alternatives: [], uncertain: true, uncertaintyReason: "Small text",
            localized: [.en: SignAnalysisMeaning(meaning: "Exit", context: "Leave here."),
                        .ja: SignAnalysisMeaning(meaning: "出口", context: "ここから出られます。")]
        )
        let card = try await sut.execute(
            draft: PersonalPhotoDraft(fileName: photoName, previewData: Data([1])),
            input: OfflineSignDraft(korean: " 출구 ", meaning: " Way out ", category: .transport,
                                    place: " Seoul station ", note: " By gate 2 "),
            language: .en, analysis: result
        )
        XCTAssertEqual(card.korean, "출구")
        XCTAssertEqual(card.id, "personal-\(cardUUID.uuidString.lowercased())")
        XCTAssertEqual(card.photo, .personal(photoName))
        XCTAssertEqual(card.meanings[.en], LocalizedMeaning(meaning: "Way out", context: "",
                                                          status: .userConfirmed))
        XCTAssertEqual(card.meanings[.ja], LocalizedMeaning(meaning: "出口",
                                                          context: "ここから出られます。", status: .aiDraft))
        XCTAssertEqual(card.places?[.en], "Seoul station")
        XCTAssertEqual(card.notes?[.en], "By gate 2")
        let saved = await learning.load()
        let isFinal = await photos.isFinal(photoName)
        XCTAssertEqual(saved.personalCards, [card])
        XCTAssertTrue(isFinal)
    }

    func testSavesLatinBrandFoundOnKoreanStreet() async throws {
        let sut = makeUseCase(photos: SavePhotoStore(), learning: SaveLearningStore())
        let card = try await sut.execute(
            draft: PersonalPhotoDraft(fileName: photoName, previewData: Data([1])),
            input: OfflineSignDraft(korean: "GS25", meaning: "Convenience store",
                                    category: .shopping), language: .en, analysis: nil)
        XCTAssertEqual(card.korean, "GS25")
        XCTAssertEqual(card.category, .shopping)
    }

    func testMissingOtherLanguageIsExplicitAndDuplicateIDLeavesDraft() async throws {
        let photos = SavePhotoStore()
        let existing = SignCard(id: "personal-\(cardUUID.uuidString.lowercased())",
                                korean: "기존", category: .shopping, photo: .personal(photoName),
                                audio: .synthesizedKorean, meanings: [:], source: .personal, ordinal: nil)
        let learning = SaveLearningStore(LearningSnapshot(personalCards: [existing]))
        let sut = makeUseCase(photos: photos, learning: learning)
        do {
            _ = try await sut.execute(draft: PersonalPhotoDraft(fileName: photoName, previewData: Data([1])),
                                      input: validInput, language: .ja, analysis: nil)
            XCTFail("Expected duplicate")
        } catch { XCTAssertEqual(error as? PersonalSignSaveError, .duplicateID) }
        let commits = await photos.commitCount()
        XCTAssertEqual(commits, 0)

        let fresh = makeUseCase(photos: photos, learning: SaveLearningStore(),
                                id: UUID(uuidString: "00000000-0000-0000-0000-000000000789")!)
        let card = try await fresh.execute(draft: PersonalPhotoDraft(fileName: photoName,
                                                                      previewData: Data([1])),
                                            input: validInput, language: .ja, analysis: nil)
        XCTAssertEqual(card.meanings[.en]?.status, .missing)
        XCTAssertEqual(card.meanings[.en]?.meaning, "")
        XCTAssertEqual(card.meanings[.ja]?.status, .userConfirmed)
    }

    func testMetadataFailureRestoresPhotoDraftForRetry() async throws {
        let photos = SavePhotoStore()
        let learning = SaveLearningStore()
        await learning.setFailWrite(true)
        let sut = makeUseCase(photos: photos, learning: learning)
        let draft = PersonalPhotoDraft(fileName: photoName, previewData: Data([1]))
        do {
            _ = try await sut.execute(draft: draft, input: validInput, language: .en, analysis: nil)
            XCTFail("Expected storage failure")
        } catch { XCTAssertEqual(error as? PersonalSignSaveError, .metadataFailed) }
        let draftRestored = await photos.isDraft(photoName)
        let finalAfterFailure = await photos.isFinal(photoName)
        let snapshotAfterFailure = await learning.load()
        XCTAssertTrue(draftRestored)
        XCTAssertFalse(finalAfterFailure)
        XCTAssertTrue(snapshotAfterFailure.personalCards.isEmpty)

        await learning.setFailWrite(false)
        _ = try await sut.execute(draft: draft, input: validInput, language: .en, analysis: nil)
        let finalAfterRetry = await photos.isFinal(photoName)
        let snapshotAfterRetry = await learning.load()
        XCTAssertTrue(finalAfterRetry)
        XCTAssertEqual(snapshotAfterRetry.personalCards.count, 1)
    }

    func testChangedKoreanDoesNotKeepOtherLanguagesOldAISuggestion() async throws {
        let photos = SavePhotoStore()
        let result = SignAnalysisResult(
            requestID: UUID(), found: true, korean: "출구", category: .transport,
            alternatives: ["입구"], uncertain: true, uncertaintyReason: "",
            localized: [.en: SignAnalysisMeaning(meaning: "Exit", context: ""),
                        .ja: SignAnalysisMeaning(meaning: "出口", context: "")]
        )
        let card = try await makeUseCase(photos: photos, learning: SaveLearningStore())
            .execute(draft: PersonalPhotoDraft(fileName: photoName, previewData: Data([1])),
                     input: OfflineSignDraft(korean: "입구", meaning: "Entrance",
                                             category: .transport),
                     language: .en, analysis: result)
        XCTAssertEqual(card.meanings[.ja]?.status, .missing)
    }

    func testFailedRollbackIsReportedInsteadOfPretendingDraftCanRetry() async {
        let photos = SavePhotoStore()
        await photos.setFailRestore(true)
        let learning = SaveLearningStore()
        await learning.setFailWrite(true)
        do {
            _ = try await makeUseCase(photos: photos, learning: learning)
                .execute(draft: PersonalPhotoDraft(fileName: photoName, previewData: Data([1])),
                         input: validInput, language: .en, analysis: nil)
            XCTFail("Expected failed rollback")
        } catch { XCTAssertEqual(error as? PersonalSignSaveError, .rollbackFailed) }
        let finalPhotoCleaned = await photos.isFinal(photoName)
        XCTAssertFalse(finalPhotoCleaned)
    }

    func testOversizedOtherLanguageSuggestionIsNotPersisted() async throws {
        let result = SignAnalysisResult(
            requestID: UUID(), found: true, korean: "출구", category: .transport,
            alternatives: [], uncertain: false, uncertaintyReason: "",
            localized: [.en: SignAnalysisMeaning(meaning: "Exit", context: ""),
                        .ja: SignAnalysisMeaning(meaning: String(repeating: "あ", count: 121),
                                                 context: "")]
        )
        let card = try await makeUseCase(photos: SavePhotoStore(), learning: SaveLearningStore())
            .execute(draft: PersonalPhotoDraft(fileName: photoName, previewData: Data([1])),
                     input: validInput, language: .en, analysis: result)
        XCTAssertEqual(card.meanings[.ja]?.status, .missing)
    }

    private var validInput: OfflineSignDraft {
        OfflineSignDraft(korean: "출구", meaning: "Exit", category: .transport, place: "Seoul")
    }

    private func makeUseCase(photos: SavePhotoStore, learning: SaveLearningStore,
                             id: UUID? = nil) -> SavePersonalSign {
        SavePersonalSign(learning: learning, catalog: EmptySaveCatalog(), photos: photos,
                         idGenerator: SaveID(value: id ?? cardUUID), clock: SaveClock())
    }
}

private struct EmptySaveCatalog: CatalogRepository {
    func loadBundledCards() async throws -> [SignCard] { [] }
}

private struct SaveID: IDGenerator {
    let value: UUID
    func newID() -> UUID { value }
}

private struct SaveClock: Clock {
    func now() -> Date { Date(timeIntervalSince1970: 100) }
}

private enum SaveFailure: Error { case write }

private actor SaveLearningStore: LearningRepository {
    private var snapshot: LearningSnapshot
    private var failWrite = false
    init(_ snapshot: LearningSnapshot = LearningSnapshot()) { self.snapshot = snapshot }
    func load() -> LearningSnapshot { snapshot }
    func replace(with snapshot: LearningSnapshot) throws {
        if failWrite { throw SaveFailure.write }
        self.snapshot = snapshot
    }
    func setFailWrite(_ value: Bool) { failWrite = value }
}

private actor SavePhotoStore: PersonalPhotoStoring {
    private var draftNames = Set<String>(["00000000-0000-0000-0000-000000000123.jpg"])
    private var finalNames = Set<String>()
    private var commits = 0
    private var failRestore = false
    func stage(_ data: Data, named name: String) {}
    func commitDraft(named name: String) throws {
        guard draftNames.remove(name) != nil else { throw SaveFailure.write }
        finalNames.insert(name)
        commits += 1
    }
    func restoreDraft(named name: String) throws {
        if failRestore { throw SaveFailure.write }
        guard finalNames.remove(name) != nil else { throw SaveFailure.write }
        draftNames.insert(name)
    }
    func discardDraft(named name: String) { draftNames.remove(name) }
    func deletePhoto(named name: String) { finalNames.remove(name) }
    func cleanupOrphanedPhotos(keeping names: Set<String>) {}
    func draftURL(named name: String) -> URL { URL(fileURLWithPath: "/tmp/\(name)") }
    func photoURL(named name: String) -> URL { URL(fileURLWithPath: "/tmp/\(name)") }
    func cleanupAbandonedDrafts() {}
    func commitCount() -> Int { commits }
    func setFailRestore(_ value: Bool) { failRestore = value }
    func isDraft(_ name: String) -> Bool { draftNames.contains(name) }
    func isFinal(_ name: String) -> Bool { finalNames.contains(name) }
}
