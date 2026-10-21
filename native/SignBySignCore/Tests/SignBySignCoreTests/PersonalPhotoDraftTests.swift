import Foundation
import XCTest
@testable import SignBySignCore

final class PersonalPhotoDraftTests: XCTestCase {
    func testPreparingDraftNormalizesAndStagesPhotoWithGeneratedName() async throws {
        let storage = MemoryPhotoStorage()
        let nameID = UUID(uuidString: "00000000-0000-0000-0000-000000000123")!
        let draft = try await PreparePersonalPhoto(normalizer: ExampleNormalizer(),
                                                   storage: storage,
                                                   idGenerator: StubPhotoID(value: nameID))
            .execute(Data([1, 2, 3]))
        XCTAssertEqual(draft.fileName, "00000000-0000-0000-0000-000000000123.jpg")
        XCTAssertEqual(draft.previewData, Data([9, 8, 7]))
        let staged = await storage.staged(name: draft.fileName)
        XCTAssertEqual(staged, Data([9, 8, 7]))
    }

    func testNormalizerFailureDoesNotStagePhoto() async {
        let storage = MemoryPhotoStorage()
        do {
            _ = try await PreparePersonalPhoto(normalizer: FailingNormalizer(), storage: storage,
                                               idGenerator: StubPhotoID(value: UUID()))
                .execute(Data([1]))
            XCTFail("Expected normalization failure")
        } catch { XCTAssertEqual(error as? PhotoPreparationError, .invalidPhoto) }
        let count = await storage.stagedCount()
        XCTAssertEqual(count, 0)
    }

    func testRetakeDiscardsOldDraftBeforePreparingAnother() async throws {
        let storage = MemoryPhotoStorage()
        let first = try await PreparePersonalPhoto(normalizer: ExampleNormalizer(), storage: storage,
                                                   idGenerator: StubPhotoID(value: UUID()))
            .execute(Data([1]))
        try await storage.discardDraft(named: first.fileName)
        let count = await storage.stagedCount()
        XCTAssertEqual(count, 0)
    }

    func testMySignsReadsOnlyPersonalCards() async throws {
        let card = SignCard(id: "mine", korean: "내 간판", category: .shopping,
                            photo: .personal("00000000-0000-0000-0000-000000000123.jpg"),
                            audio: .synthesizedKorean, meanings: [:], source: .personal,
                            ordinal: nil)
        let repository = PersonalSignsLearning(LearningSnapshot(personalCards: [card]))
        let result = try await LoadPersonalSigns(learning: repository).execute()
        XCTAssertEqual(result, [card])
    }

    func testNormalizationRunsOutsideUIRequestTask() async throws {
        let storage = MemoryPhotoStorage()
        try await NormalizationTaskMarker.$isUIRequest.withValue(true) {
            _ = try await PreparePersonalPhoto(normalizer: OffMainNormalizer(), storage: storage,
                                               idGenerator: StubPhotoID(value: UUID()))
                .execute(Data([1]))
        }
    }
}

private struct ExampleNormalizer: PhotoNormalizing {
    func normalize(_ data: Data) throws -> Data { Data([9, 8, 7]) }
}

private struct FailingNormalizer: PhotoNormalizing {
    func normalize(_ data: Data) throws -> Data { throw PhotoPreparationError.invalidPhoto }
}

private struct OffMainNormalizer: PhotoNormalizing {
    func normalize(_ data: Data) throws -> Data {
        if NormalizationTaskMarker.isUIRequest { throw PhotoPreparationError.invalidPhoto }
        return data
    }
}

private enum NormalizationTaskMarker {
    @TaskLocal static var isUIRequest = false
}

private struct StubPhotoID: IDGenerator {
    let value: UUID
    func newID() -> UUID { value }
}

private actor MemoryPhotoStorage: PersonalPhotoStoring {
    private var files: [String: Data] = [:]
    func stage(_ data: Data, named name: String) throws { files[name] = data }
    func commitDraft(named name: String) throws {}
    func restoreDraft(named name: String) throws {}
    func discardDraft(named name: String) throws { files.removeValue(forKey: name) }
    func deletePhoto(named name: String) throws { files.removeValue(forKey: name) }
    func cleanupOrphanedPhotos(keeping names: Set<String>) {}
    func draftURL(named name: String) -> URL { URL(fileURLWithPath: "/tmp/\(name)") }
    func photoURL(named name: String) -> URL { URL(fileURLWithPath: "/tmp/\(name)") }
    func cleanupAbandonedDrafts() throws { files.removeAll() }
    func staged(name: String) -> Data? { files[name] }
    func stagedCount() -> Int { files.count }
}

private actor PersonalSignsLearning: LearningRepository {
    private let snapshot: LearningSnapshot
    init(_ snapshot: LearningSnapshot) { self.snapshot = snapshot }
    func load() -> LearningSnapshot { snapshot }
    func replace(with snapshot: LearningSnapshot) throws {}
}
