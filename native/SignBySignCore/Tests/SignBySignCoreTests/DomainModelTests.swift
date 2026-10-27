import Foundation
import Testing
@testable import SignBySignCore

private func sampleCard() -> SignCard {
    SignCard(
        id: "exit", korean: "출구", category: .transport,
        photo: .bundled("exit.jpg"), audio: .bundled("exit.mp3"),
        meanings: [
            .en: LocalizedMeaning(meaning: "Exit", context: "Follow this sign to leave the station.", status: .curated),
            .ja: LocalizedMeaning(meaning: "出口", context: "駅から出るときに探す表示です。", status: .curated)
        ],
        source: .bundled, ordinal: 1
    )
}

@Test func cardIdentityIsIndependentOfPresentationLanguage() throws {
    let card = sampleCard()
    #expect(card.id == "exit")
    #expect(card.meaning(for: .en)?.meaning == "Exit")
    #expect(card.meaning(for: .ja)?.meaning == "出口")
    let restored = try JSONDecoder().decode(SignCard.self, from: JSONEncoder().encode(card))
    #expect(card.id == restored.id)
}

@Test func missingLanguageDoesNotSilentlyFallBackToEnglish() {
    let card = SignCard(
        id: "personal-1", korean: "사진관", category: .shopping,
        photo: .personal("photos/1.jpg"), audio: .synthesizedKorean,
        meanings: [.en: LocalizedMeaning(meaning: "Photo studio", context: "", status: .userConfirmed)],
        source: .personal, ordinal: nil
    )
    #expect(card.meaning(for: .ja) == nil)
}

@Test func categoryAndGroupIDsRemainStableAcrossLanguages() {
    #expect(SignCategory.restrooms.group == .mustKnow)
    #expect(SignCategory.cafes.group == .exploreMore)
    #expect(SignCategory.transport.rawValue == "transport")
    #expect(TravelFocus.allSigns.rawValue == "all")
}

@Test func medicalCategoryLoadsLegacyHealthCardsWithoutLosingSavedSelections() throws {
    #expect(SignCategory.medical.rawValue == "medical")
    #expect(SignCategory.medical.group == .mustKnow)
    #expect(try JSONDecoder().decode(SignCategory.self, from: Data("\"health\"".utf8)) == .medical)
    #expect(String(decoding: try JSONEncoder().encode(SignCategory.medical), as: UTF8.self) == "\"medical\"")
}

@Test func sessionRejectsEmptyDuplicateAndInvalidPosition() {
    #expect(throws: SessionValidationError.emptyCards) {
        try StudySession(id: UUID(), mode: .general, cardIDs: [])
    }
    #expect(throws: SessionValidationError.duplicateCardID) {
        try StudySession(id: UUID(), mode: .general, cardIDs: ["a", "a"])
    }
    #expect(throws: SessionValidationError.emptyCardID) {
        try StudySession(id: UUID(), mode: .general, cardIDs: [" "])
    }
    #expect(throws: SessionValidationError.invalidIndex) {
        try StudySession(id: UUID(), mode: .general, cardIDs: ["a"], index: 1)
    }
}

@Test func sessionRejectsAutoplayForUnseenCard() {
    #expect(throws: SessionValidationError.autoplayOutsideAnsweredCards) {
        try StudySession(id: UUID(), mode: .general, cardIDs: ["a", "b"], autoPlayedIDs: ["b"])
    }
}

@Test func sessionRejectsFutureOrUnansweredExplanationResponses() {
    #expect(throws: SessionValidationError.responseOutsideCompletedCards) {
        try StudySession(id: UUID(), mode: .general, cardIDs: ["a", "b"], responses: ["b": .known])
    }
    #expect(throws: SessionValidationError.currentCardNotAnswered) {
        try StudySession(id: UUID(), mode: .general, cardIDs: ["a"], phase: .explanation)
    }
    #expect(throws: SessionValidationError.incompletePriorResponses) {
        try StudySession(id: UUID(), mode: .general, cardIDs: ["a", "b"], index: 1)
    }
}

@Test func sessionRoundTripPreservesIDsResponsesAndAutoplay() throws {
    let id = UUID()
    let session = try StudySession(
        id: id, mode: .general, selectedGroup: .allSigns, selectedCategory: .transport,
        cardIDs: ["exit", "restroom"], index: 1, phase: .explanation,
        responses: ["exit": .known, "restroom": .unknown], autoPlayedIDs: ["restroom"]
    )
    let decoded = try JSONDecoder().decode(StudySession.self, from: JSONEncoder().encode(session))
    #expect(decoded == session)
    #expect(decoded.id == id)
}

@Test func sessionStateReplacementIsValidatedBeforeItCanBeUsed() throws {
    let original = try StudySession(id: UUID(), mode: .general, cardIDs: ["a", "b"])
    #expect(throws: SessionValidationError.incompletePriorResponses) {
        try original.replacingState(index: 1, phase: .card, responses: [:], autoPlayedIDs: [])
    }
    let next = try original.replacingState(
        index: 1, phase: .card, responses: ["a": .known], autoPlayedIDs: []
    )
    #expect(original.index == 0)
    #expect(next.currentCardID == "b")
}

@Test func decodingInvalidSessionFails() throws {
    let session = try StudySession(id: UUID(), mode: .general, cardIDs: ["a", "b"])
    let data = try JSONEncoder().encode(session)
    var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    object["cardIDs"] = ["a", "a"]
    let invalid = try JSONSerialization.data(withJSONObject: object)
    #expect(throws: DecodingError.self) {
        try JSONDecoder().decode(StudySession.self, from: invalid)
    }
}

@Test func progressUsesLatestChoiceToDetermineReview() {
    let reviewed = LearningProgress(choice: .unknown, answeredAt: Date(timeIntervalSince1970: 1))
    let learned = LearningProgress(choice: .known, answeredAt: Date(timeIntervalSince1970: 2))
    #expect(reviewed.needsReview)
    #expect(!learned.needsReview)
}

@Test func summaryCountsMustMatchAnswers() {
    #expect(throws: SessionValidationError.invalidSummary) {
        try SessionSummary(completed: 2, known: 2, unknown: 1)
    }
    let summary = try? SessionSummary(completed: 3, known: 2, unknown: 1)
    #expect(summary?.completed == 3)
}

@Test func snapshotKeepsPersonalCardAndProgressByID() {
    let card = sampleCard()
    let snapshot = LearningSnapshot(
        personalCards: [card], progress: [card.id: LearningProgress(choice: .unknown, answeredAt: Date(timeIntervalSince1970: 1))]
    )
    #expect(snapshot.progress["exit"]?.needsReview == true)
}

@Test func screenStateCanRepresentEveryPrototypeDestination() {
    #expect(AppScreen.allCases.count == 12)
    #expect(AppScreen.explanation.rawValue == "S03")
    #expect(AppOverlay.allCases.count == 5)
}
