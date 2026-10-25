import XCTest
@testable import SignBySignCore

final class NearbyBusinessMatcherTests: XCTestCase {
    private let matcher = NearbyBusinessMatcher()

    func testMatchesUniqueNearbyBranchForLatinBrand() {
        let result = matcher.match(
            photographedName: "GS25",
            visualCategory: .shopping,
            candidates: [
                .init(id: "a", name: "GS25 강남역점", distanceMeters: 32, category: .shopping),
                .init(id: "b", name: "GS25 선릉점", distanceMeters: 430, category: .shopping)
            ])
        XCTAssertEqual(result, .match(id: "a", category: .shopping, agreement: .agrees))
    }

    func testDoesNotChooseBetweenTwoNearbyBranches() {
        let result = matcher.match(
            photographedName: "GS25", visualCategory: .shopping,
            candidates: [
                .init(id: "a", name: "GS25 강남역점", distanceMeters: 32, category: .shopping),
                .init(id: "b", name: "GS25 강남중앙점", distanceMeters: 65, category: .shopping)
            ])
        XCTAssertEqual(result, .ambiguous(ids: ["a", "b"]))
    }

    func testMapCategoryCanSuggestButCannotSilentlyOverridePhoto() {
        let candidate = NearbyBusinessCandidate(id: "a", name: "24시감자탕", distanceMeters: 22,
                                                category: .restaurants)
        XCTAssertEqual(matcher.match(photographedName: "24시감자탕", visualCategory: nil,
                                     candidates: [candidate]),
                       .match(id: "a", category: .restaurants, agreement: .suggests))
        XCTAssertEqual(matcher.match(photographedName: "24시감자탕", visualCategory: .cafes,
                                     candidates: [candidate]),
                       .match(id: "a", category: .restaurants, agreement: .conflicts))
    }

    func testUnrelatedNameAndFarListingDoNotMatch() {
        let candidates = [
            NearbyBusinessCandidate(id: "a", name: "GS25", distanceMeters: 300, category: .shopping),
            NearbyBusinessCandidate(id: "b", name: "CU", distanceMeters: 20, category: .shopping)
        ]
        XCTAssertEqual(matcher.match(photographedName: "GS25", visualCategory: nil,
                                     candidates: candidates), .noMatch)
    }

    func testShortBrandRequiresExactNameAndNeverGuessesBranch() {
        let candidates = [
            NearbyBusinessCandidate(id: "a", name: "CU", distanceMeters: 20, category: .shopping),
            NearbyBusinessCandidate(id: "b", name: "CU 서초점", distanceMeters: 40, category: .shopping)
        ]
        XCTAssertEqual(matcher.match(photographedName: "CU", visualCategory: nil,
                                     candidates: candidates),
                       .match(id: "a", category: .shopping, agreement: .suggests))
    }
}
