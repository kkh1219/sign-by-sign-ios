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
