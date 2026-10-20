import XCTest
@testable import SignBySignCore

final class LoadAppearanceTests: XCTestCase {
    func testLoadsSavedDarkAppearance() async throws {
        let sut = LoadAppearance(preferences: FakePreferences(appearance: .dark))
        let appearance = try await sut.execute()
        XCTAssertEqual(appearance, .dark)
    }

    func testLoadsDefaultLightAppearance() async throws {
        let sut = LoadAppearance(preferences: FakePreferences(appearance: .light))
        let appearance = try await sut.execute()
        XCTAssertEqual(appearance, .light)
    }

    func testPropagatesStorageFailure() async {
        let sut = LoadAppearance(preferences: FakePreferences(shouldFail: true))
        do {
            _ = try await sut.execute()
            XCTFail("Expected storage failure")
        } catch {
            XCTAssertTrue(error is TestError)
        }
    }
}

private enum TestError: Error { case unavailable }

private struct FakePreferences: PreferencesRepository {
    var appearance: Appearance = .light
    var shouldFail = false

    func load() async throws -> AppPreferences {
        if shouldFail { throw TestError.unavailable }
        return AppPreferences(appearance: appearance)
    }

    func replace(with preferences: AppPreferences) async throws {}
}
