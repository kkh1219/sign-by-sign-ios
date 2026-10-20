import XCTest
@testable import SignBySignCore

final class CompleteOnboardingTests: XCTestCase {
    func testCompletionIsWrittenOnlyAfterStartAndPreservesPreferences() async throws {
        let original = AppPreferences(language: .ja, appearance: .dark, autoPlay: false,
                                      completedOnboarding: false, selectedFocus: .exploreMore)
        let repository = RecordingPreferences(value: original)
        let sut = CompleteOnboarding(preferences: repository)

        let before = await repository.current()
        XCTAssertEqual(before, original)
        let writesBefore = await repository.writeCount()
        XCTAssertEqual(writesBefore, 0)

        try await sut.execute()
        let after = await repository.current()
        XCTAssertTrue(after.completedOnboarding)
        XCTAssertEqual(after.language, .ja)
        XCTAssertEqual(after.appearance, .dark)
        XCTAssertEqual(after.selectedFocus, .exploreMore)
        let writesAfter = await repository.writeCount()
        XCTAssertEqual(writesAfter, 1)
    }

    func testRepeatedStartDoesNotWriteAgain() async throws {
        let repository = RecordingPreferences(value: AppPreferences())
        let sut = CompleteOnboarding(preferences: repository)
        try await sut.execute()
        try await sut.execute()
        let writes = await repository.writeCount()
        XCTAssertEqual(writes, 1)
    }

    func testWriteFailureLeavesOnboardingIncomplete() async {
        let repository = RecordingPreferences(value: AppPreferences(), failWrite: true)
        let sut = CompleteOnboarding(preferences: repository)
        do {
            try await sut.execute()
            XCTFail("Expected write failure")
        } catch {
            XCTAssertTrue(error is RecordingError)
        }
        let saved = await repository.current()
        XCTAssertFalse(saved.completedOnboarding)
    }
}

private enum RecordingError: Error { case writeFailed }

private actor RecordingPreferences: PreferencesRepository {
    private var value: AppPreferences
    private var writes = 0
    private let failWrite: Bool

    init(value: AppPreferences, failWrite: Bool = false) {
        self.value = value
        self.failWrite = failWrite
    }

    func load() throws -> AppPreferences { value }
    func replace(with preferences: AppPreferences) throws {
        if failWrite { throw RecordingError.writeFailed }
        value = preferences
        writes += 1
    }
    func current() -> AppPreferences { value }
    func writeCount() -> Int { writes }
}
