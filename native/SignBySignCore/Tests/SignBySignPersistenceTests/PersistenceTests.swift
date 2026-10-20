import Foundation
import Testing
import SignBySignCore
@testable import SignBySignPersistence

private func makeTemporaryURL() throws -> URL {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("signbysign-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory.appendingPathComponent("learning.json")
}

private func sampleSnapshot() throws -> LearningSnapshot {
    let session = try StudySession(
        id: UUID(), mode: .general, selectedGroup: .allSigns,
        cardIDs: ["exit", "restroom"], index: 1, phase: .explanation,
        responses: ["exit": .known, "restroom": .unknown], autoPlayedIDs: ["restroom"]
    )
    return LearningSnapshot(
        personalCards: [],
        progress: ["restroom": LearningProgress(choice: .unknown, answeredAt: Date(timeIntervalSince1970: 100))],
        activeSession: session,
        lastSummary: try SessionSummary(completed: 1, known: 0, unknown: 1)
    )
}

private final class FailingStore: SnapshotDataStore, @unchecked Sendable {
    enum Failure: Error { case writeDenied }
    private let lock = NSLock()
    private var data: Data?
    private var shouldFail = false

    func read() throws -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return data
    }
    func writeAtomically(_ newData: Data) throws {
        lock.lock()
        defer { lock.unlock() }
        if shouldFail { throw Failure.writeDenied }
        data = newData
    }
    func failNextWrite() {
        lock.lock()
        defer { lock.unlock() }
        shouldFail = true
    }
}

@Test func firstLaunchHasEmptySnapshotWithoutCreatingAFile() async throws {
    let url = try makeTemporaryURL()
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
    let repository = FileLearningRepository(store: FileSnapshotDataStore(url: url))

    #expect(try await repository.load() == LearningSnapshot())
    #expect(!FileManager.default.fileExists(atPath: url.path))
}

@Test func savedLearningStateRestoresInANewRepositoryInstance() async throws {
    let url = try makeTemporaryURL()
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
    let expected = try sampleSnapshot()
    let repository = FileLearningRepository(store: FileSnapshotDataStore(url: url))

    try await repository.replace(with: expected)
    let relaunched = FileLearningRepository(store: FileSnapshotDataStore(url: url))
    let restored = try await relaunched.load()
    #expect(restored == expected)
    #expect(restored.activeSession?.currentCardID == "restroom")

    let root = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    #expect(root["schemaVersion"] as? Int == 1)
}

@Test func failedWriteLeavesPreviousSnapshotReadable() async throws {
    let store = FailingStore()
    let repository = FileLearningRepository(store: store)
    let original = try sampleSnapshot()
    try await repository.replace(with: original)
    store.failNextWrite()

    await #expect(throws: FailingStore.Failure.writeDenied) {
        try await repository.replace(with: LearningSnapshot())
    }
    #expect(try await repository.load() == original)
}

@Test func corruptFileIsReportedAndPreserved() async throws {
    let url = try makeTemporaryURL()
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
    let bytes = Data("not-json".utf8)
    try bytes.write(to: url)
    let repository = FileLearningRepository(store: FileSnapshotDataStore(url: url))

    await #expect(throws: PersistenceError.corruptSnapshot) {
        try await repository.load()
    }
    await #expect(throws: PersistenceError.corruptSnapshot) {
        try await repository.replace(with: LearningSnapshot())
    }
    #expect(try Data(contentsOf: url) == bytes)
}

@Test func unknownSchemaVersionIsReportedWithoutReplacingTheFile() async throws {
    let url = try makeTemporaryURL()
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
    let bytes = Data(#"{"schemaVersion":99,"snapshot":{}}"#.utf8)
    try bytes.write(to: url)
    let repository = FileLearningRepository(store: FileSnapshotDataStore(url: url))

    await #expect(throws: PersistenceError.unsupportedSchema(99)) {
        try await repository.load()
    }
    await #expect(throws: PersistenceError.unsupportedSchema(99)) {
        try await repository.replace(with: LearningSnapshot())
    }
    #expect(try Data(contentsOf: url) == bytes)
}

@Test func settingsPersistSeparatelyAcrossRepositoryInstances() async throws {
    let suite = "SignBySignTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let first = try UserDefaultsPreferencesRepository(suiteName: suite, preferredLanguageTags: { ["ja-JP", "en-US"] })
    #expect(try await first.load().language == .ja)

    var changed = try await first.load()
    changed.language = .en
    changed.appearance = .dark
    changed.completedOnboarding = true
    changed.selectedFocus = .allSigns
    try await first.replace(with: changed)

    let reopened = try UserDefaultsPreferencesRepository(suiteName: suite, preferredLanguageTags: { ["ja-JP"] })
    #expect(try await reopened.load() == changed)
}

@Test func unsupportedDeviceLanguageFallsBackToEnglish() async throws {
    let suite = "SignBySignTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let repository = try UserDefaultsPreferencesRepository(suiteName: suite, preferredLanguageTags: { ["fr-FR"] })
    #expect(try await repository.load().language == .en)
}

@Test func corruptSettingsAreNotMistakenForFirstLaunch() async throws {
    let suite = "SignBySignTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(Data("bad".utf8), forKey: UserDefaultsPreferencesRepository.storageKey)
    let repository = try UserDefaultsPreferencesRepository(suiteName: suite)
    await #expect(throws: PersistenceError.corruptPreferences) {
        try await repository.load()
    }
}

@Test func wrongUserDefaultsValueTypeIsReportedAsCorrupt() async throws {
    let suite = "SignBySignTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set("unexpected string", forKey: UserDefaultsPreferencesRepository.storageKey)
    let repository = try UserDefaultsPreferencesRepository(suiteName: suite)
    await #expect(throws: PersistenceError.corruptPreferences) {
        try await repository.load()
    }
}

@Test func startupReadsLearningBeforeOnboardingAndSurfacesCorruption() async throws {
    let url = try makeTemporaryURL()
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
    try Data("bad".utf8).write(to: url)
    let suite = "SignBySignTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let status = PersistedOnboardingStatus(
        learning: FileLearningRepository(store: FileSnapshotDataStore(url: url)),
        preferences: try UserDefaultsPreferencesRepository(suiteName: suite)
    )
    await #expect(throws: PersistenceError.corruptSnapshot) {
        try await status.hasCompletedOnboarding()
    }
}

@Test func injectedClockAndIDAreDeterministic() {
    let now = Date(timeIntervalSince1970: 123)
    let id = UUID(uuidString: "00000000-0000-0000-0000-000000000123")!
    #expect(FixedClock(value: now).now() == now)
    #expect(FixedIDGenerator(value: id).newID() == id)
}
