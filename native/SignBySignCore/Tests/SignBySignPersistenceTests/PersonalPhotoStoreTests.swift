import Foundation
import Testing
import SignBySignCore
@testable import SignBySignPersistence

private func photoRoot() throws -> URL {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("signbysign-photos-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    return root
}

private let photoName = "00000000-0000-0000-0000-000000000123.jpg"

@Test func stagedPhotoMovesToFinalAndCanBeDeleted() async throws {
    let root = try photoRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let store = FilePersonalPhotoStore(rootURL: root)
    let bytes = Data([0xFF, 0xD8, 0xFF])
    try await store.stage(bytes, named: photoName)
    #expect(FileManager.default.fileExists(atPath: await store.draftURL(named: photoName).path))
    try await store.commitDraft(named: photoName)
    #expect(!FileManager.default.fileExists(atPath: await store.draftURL(named: photoName).path))
    #expect(try Data(contentsOf: await store.photoURL(named: photoName)) == bytes)
    try await store.deletePhoto(named: photoName)
    #expect(!FileManager.default.fileExists(atPath: await store.photoURL(named: photoName).path))
}

@Test func cancelAndRelaunchRemoveUnfinishedDraftsWithoutTouchingFinalPhotos() async throws {
    let root = try photoRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let store = FilePersonalPhotoStore(rootURL: root)
    try await store.stage(Data([1]), named: photoName)
    try await store.discardDraft(named: photoName)
    #expect(!FileManager.default.fileExists(atPath: await store.draftURL(named: photoName).path))
    try await store.stage(Data([2]), named: photoName)
    let second = "00000000-0000-0000-0000-000000000124.jpg"
    try await store.stage(Data([3]), named: second)
    try await store.commitDraft(named: second)
    try await FilePersonalPhotoStore(rootURL: root).cleanupAbandonedDrafts()
    #expect(!FileManager.default.fileExists(atPath: await store.draftURL(named: photoName).path))
    #expect(try Data(contentsOf: await store.photoURL(named: second)) == Data([3]))
}

@Test func invalidNameAndFailedWriteLeaveNoPhoto() async throws {
    let root = try photoRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let store = FilePersonalPhotoStore(rootURL: root)
    await #expect(throws: PhotoStoreError.invalidName) {
        try await store.stage(Data([1]), named: "../escape.jpg")
    }
    let blocked = root.appendingPathComponent("drafts")
    try Data([4]).write(to: blocked)
    await #expect(throws: Error.self) {
        try await store.stage(Data([1]), named: photoName)
    }
    #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent("photos/\(photoName)").path))
}

@Test func savePersonalSignPersistsPhotoAndAppearsInAllAndPersonalStudyAfterRelaunch() async throws {
    let root = try photoRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let photos = FilePersonalPhotoStore(rootURL: root)
    let learningURL = root.appendingPathComponent("learning.json")
    let repository = FileLearningRepository(store: FileSnapshotDataStore(url: learningURL))
    try await photos.stage(Data([1, 2, 3]), named: photoName)
    let sut = SavePersonalSign(learning: repository, catalog: EmptyPersonalCatalog(),
                               photos: photos, idGenerator: FixedPersonalID(), clock: FixedPersonalClock())
    let card = try await sut.execute(
        draft: PersonalPhotoDraft(fileName: photoName, previewData: Data([1, 2, 3])),
        input: OfflineSignDraft(korean: "출구", meaning: "Exit", category: .transport,
                                place: "Seoul", note: "By the gate"),
        language: .en, analysis: nil
    )
    let reopened = FileLearningRepository(store: FileSnapshotDataStore(url: learningURL))
    #expect(try await reopened.load().personalCards == [card])
    #expect(try Data(contentsOf: await photos.photoURL(named: photoName)) == Data([1, 2, 3]))
    let all = try await PrepareStudySession(catalog: EmptyPersonalCatalog(), learning: reopened,
                                            preferences: FixedPersonalPreferences(focus: .allSigns))
        .execute(mode: .general)
    let personal = try await PrepareStudySession(catalog: EmptyPersonalCatalog(), learning: reopened,
                                                 preferences: FixedPersonalPreferences(focus: .allSigns))
        .execute(mode: .personal)
    #expect(all.cardIDs == [card.id])
    #expect(personal.cardIDs == [card.id])
}

@Test func failedMetadataWriteMovesCommittedPhotoBackToDraftForRetry() async throws {
    let root = try photoRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let photos = FilePersonalPhotoStore(rootURL: root)
    try await photos.stage(Data([4, 5]), named: photoName)
    let repository = FileLearningRepository(store: FailingPersonalSnapshotStore())
    let sut = SavePersonalSign(learning: repository, catalog: EmptyPersonalCatalog(),
                               photos: photos, idGenerator: FixedPersonalID(), clock: FixedPersonalClock())
    await #expect(throws: PersonalSignSaveError.metadataFailed) {
        _ = try await sut.execute(
            draft: PersonalPhotoDraft(fileName: photoName, previewData: Data([4, 5])),
            input: OfflineSignDraft(korean: "출구", meaning: "Exit", category: .transport),
            language: .en, analysis: nil
        )
    }
    #expect(try Data(contentsOf: await photos.draftURL(named: photoName)) == Data([4, 5]))
    #expect(!FileManager.default.fileExists(atPath: await photos.photoURL(named: photoName).path))
}

@Test func deletedPersonalSignAndPhotoStayRemovedAfterRelaunch() async throws {
    let root = try photoRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let photos = FilePersonalPhotoStore(rootURL: root)
    let learningURL = root.appendingPathComponent("learning.json")
    let repository = FileLearningRepository(store: FileSnapshotDataStore(url: learningURL))
    try await photos.stage(Data([1, 2, 3]), named: photoName)
    let card = try await SavePersonalSign(
        learning: repository, catalog: EmptyPersonalCatalog(), photos: photos,
        idGenerator: FixedPersonalID(), clock: FixedPersonalClock()
    ).execute(draft: PersonalPhotoDraft(fileName: photoName, previewData: Data([1, 2, 3])),
              input: OfflineSignDraft(korean: "출구", meaning: "Exit", category: .transport),
              language: .en, analysis: nil)
    let outcome = try await DeletePersonalSign(learning: repository, photos: photos)
        .execute(cardID: card.id)
    #expect(outcome == .deleted(activeSessionEnded: false, photoCleanupPending: false))
    let reopened = FileLearningRepository(store: FileSnapshotDataStore(url: learningURL))
    #expect(try await reopened.load().personalCards.isEmpty)
    #expect(!FileManager.default.fileExists(atPath: await photos.photoURL(named: photoName).path))
}

@Test func orphanPhotoCleanupPreservesReferencedPhotoAfterRelaunch() async throws {
    let root = try photoRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let photos = FilePersonalPhotoStore(rootURL: root)
    let other = "00000000-0000-0000-0000-000000000124.jpg"
    try await photos.stage(Data([1]), named: photoName)
    try await photos.commitDraft(named: photoName)
    try await photos.stage(Data([2]), named: other)
    try await photos.commitDraft(named: other)
    try await photos.cleanupOrphanedPhotos(keeping: [photoName])
    #expect(FileManager.default.fileExists(atPath: await photos.photoURL(named: photoName).path))
    #expect(!FileManager.default.fileExists(atPath: await photos.photoURL(named: other).path))
}

private struct EmptyPersonalCatalog: CatalogRepository {
    func loadBundledCards() async throws -> [SignCard] { [] }
}

private struct FixedPersonalID: IDGenerator {
    func newID() -> UUID { UUID(uuidString: "00000000-0000-0000-0000-000000000456")! }
}

private struct FixedPersonalClock: Clock {
    func now() -> Date { Date(timeIntervalSince1970: 100) }
}

private struct FixedPersonalPreferences: PreferencesRepository {
    let focus: TravelFocus
    func load() -> AppPreferences { AppPreferences(selectedFocus: focus) }
    func replace(with preferences: AppPreferences) {}
}

private struct FailingPersonalSnapshotStore: SnapshotDataStore {
    func read() -> Data? { nil }
    func writeAtomically(_ data: Data) throws { throw PersistenceError.storageUnavailable }
}
