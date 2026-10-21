import Foundation
import XCTest
@testable import SignBySignCore

final class PersonalSignManagementTests: XCTestCase {
    private let photoName = "00000000-0000-0000-0000-000000000123.jpg"

    func testDeleteRemovesCardProgressAndAnySessionOrSummaryReference() async throws {
        let card = personalCard()
        let session = try StudySession(id: UUID(), mode: .personal, selectedGroup: nil,
                                       selectedCategory: nil, cardIDs: [card.id])
        let summary = try SessionSummary(completed: 1, known: 0, unknown: 1,
                                         reviewCardIDs: [card.id])
        let learning = ManagedLearningStore(LearningSnapshot(
            personalCards: [card],
            progress: [card.id: LearningProgress(choice: .unknown, answeredAt: .now)],
            activeSession: session, lastSummary: summary
        ))
        let photos = ManagedPhotoStore([photoName])
        let outcome = try await DeletePersonalSign(learning: learning, photos: photos)
            .execute(cardID: card.id)
        XCTAssertEqual(outcome, .deleted(activeSessionEnded: true, photoCleanupPending: false))
        let saved = await learning.snapshot()
        XCTAssertTrue(saved.personalCards.isEmpty)
        XCTAssertNil(saved.progress[card.id])
        XCTAssertNil(saved.activeSession)
        XCTAssertNil(saved.lastSummary)
        let photoExists = await photos.contains(photoName)
        XCTAssertFalse(photoExists)
    }

    func testPhotoRemovalFailureKeepsMetadataDeletedAndCleanupCanRetry() async throws {
        let card = personalCard()
        let learning = ManagedLearningStore(LearningSnapshot(personalCards: [card]))
        let photos = ManagedPhotoStore([photoName])
        await photos.setFailDelete(true)
        let outcome = try await DeletePersonalSign(learning: learning, photos: photos)
            .execute(cardID: card.id)
        XCTAssertEqual(outcome, .deleted(activeSessionEnded: false, photoCleanupPending: true))
        let saved = await learning.snapshot()
        XCTAssertTrue(saved.personalCards.isEmpty)
        let photoStillExists = await photos.contains(photoName)
        XCTAssertTrue(photoStillExists)
        await photos.setFailDelete(false)
        try await CleanupOrphanedPersonalPhotos(learning: learning, photos: photos).execute()
        let photoAfterCleanup = await photos.contains(photoName)
        XCTAssertFalse(photoAfterCleanup)
    }

    func testMetadataWriteFailureKeepsCardPhotoAndProgress() async {
        let card = personalCard()
        let original = LearningSnapshot(
            personalCards: [card],
            progress: [card.id: LearningProgress(choice: .known, answeredAt: .now)]
        )
        let learning = ManagedLearningStore(original)
        await learning.setFailWrite(true)
        let photos = ManagedPhotoStore([photoName])
        do {
            _ = try await DeletePersonalSign(learning: learning, photos: photos)
                .execute(cardID: card.id)
            XCTFail("Expected metadata error")
        } catch { XCTAssertEqual(error as? PersonalSignDeleteError, .metadataFailed) }
        let saved = await learning.snapshot()
        XCTAssertEqual(saved, original)
        let photoExists = await photos.contains(photoName)
        XCTAssertTrue(photoExists)
    }

    func testCleanupKeepsReferencedPhotoAndDoesNothingIfLearningCannotLoad() async throws {
        let card = personalCard()
        let extra = "00000000-0000-0000-0000-000000000124.jpg"
        let learning = ManagedLearningStore(LearningSnapshot(personalCards: [card]))
        let photos = ManagedPhotoStore([photoName, extra])
        try await CleanupOrphanedPersonalPhotos(learning: learning, photos: photos).execute()
        let kept = await photos.contains(photoName)
        let removed = await photos.contains(extra)
        XCTAssertTrue(kept)
        XCTAssertFalse(removed)
        await learning.setFailLoad(true)
        await photos.add(extra)
        do {
            try await CleanupOrphanedPersonalPhotos(learning: learning, photos: photos).execute()
            XCTFail("Expected load failure")
        } catch {}
        let extraStillExists = await photos.contains(extra)
        XCTAssertTrue(extraStillExists)
    }

    func testEditingJapaneseMissingMeaningConfirmsOnlyJapanese() async throws {
        let card = personalCard()
        let learning = ManagedLearningStore(LearningSnapshot(personalCards: [card]))
        let updated = try await EditPersonalSign(learning: learning).execute(
            cardID: card.id, language: .ja,
            input: PersonalSignEditInput(meaning: "出口", place: "ソウル駅", note: "改札のそば")
        )
        XCTAssertEqual(updated.meanings[.ja]?.status, .userConfirmed)
        XCTAssertEqual(updated.meanings[.ja]?.meaning, "出口")
        XCTAssertEqual(updated.meanings[.en], card.meanings[.en])
        XCTAssertEqual(updated.places?[.ja], "ソウル駅")
        XCTAssertEqual(updated.notes?[.ja], "改札のそば")
        let saved = await learning.snapshot()
        XCTAssertEqual(saved.personalCards, [updated])
    }

    func testEditingRequiresMeaningAndPreservesSavedDataOnFailure() async {
        let card = personalCard()
        let original = LearningSnapshot(personalCards: [card])
        let learning = ManagedLearningStore(original)
        let editor = EditPersonalSign(learning: learning)
        do {
            _ = try await editor.execute(cardID: card.id, language: .ja,
                                         input: PersonalSignEditInput(meaning: " "))
            XCTFail("Expected validation failure")
        } catch { XCTAssertEqual(error as? PersonalSignEditError, .missingMeaning) }
        await learning.setFailWrite(true)
        do {
            _ = try await editor.execute(cardID: card.id, language: .ja,
                                         input: PersonalSignEditInput(meaning: "出口"))
            XCTFail("Expected write failure")
        } catch { XCTAssertEqual(error as? PersonalSignEditError, .metadataFailed) }
        let saved = await learning.snapshot()
        XCTAssertEqual(saved, original)
    }

    private func personalCard() -> SignCard {
        SignCard(id: "personal-123", korean: "출구", category: .transport,
                 photo: .personal(photoName), audio: .synthesizedKorean,
                 meanings: [.en: LocalizedMeaning(meaning: "Exit", context: "", status: .userConfirmed),
                            .ja: LocalizedMeaning(meaning: "", context: "", status: .missing)],
                 source: .personal, ordinal: nil, places: [.en: "Seoul"])
    }
}

private enum ManagedStoreFailure: Error { case failed }

private actor ManagedLearningStore: LearningRepository {
    private var value: LearningSnapshot
    private var failWrite = false
    private var failLoad = false
    init(_ value: LearningSnapshot) { self.value = value }
    func load() throws -> LearningSnapshot {
        if failLoad { throw ManagedStoreFailure.failed }
        return value
    }
    func replace(with snapshot: LearningSnapshot) throws {
        if failWrite { throw ManagedStoreFailure.failed }
        value = snapshot
    }
    func snapshot() -> LearningSnapshot { value }
    func setFailWrite(_ fail: Bool) { failWrite = fail }
    func setFailLoad(_ fail: Bool) { failLoad = fail }
}

private actor ManagedPhotoStore: PersonalPhotoStoring {
    private var names: Set<String>
    private var failDelete = false
    init(_ names: Set<String>) { self.names = names }
    func stage(_ data: Data, named name: String) {}
    func commitDraft(named name: String) {}
    func restoreDraft(named name: String) {}
    func discardDraft(named name: String) {}
    func deletePhoto(named name: String) throws {
        if failDelete { throw ManagedStoreFailure.failed }
        names.remove(name)
    }
    func cleanupOrphanedPhotos(keeping namesToKeep: Set<String>) throws {
        if failDelete { throw ManagedStoreFailure.failed }
        names.formIntersection(namesToKeep)
    }
    func draftURL(named name: String) -> URL { URL(fileURLWithPath: "/tmp/\(name)") }
    func photoURL(named name: String) -> URL { URL(fileURLWithPath: "/tmp/\(name)") }
    func cleanupAbandonedDrafts() {}
    func contains(_ name: String) -> Bool { names.contains(name) }
    func add(_ name: String) { names.insert(name) }
    func setFailDelete(_ fail: Bool) { failDelete = fail }
}
