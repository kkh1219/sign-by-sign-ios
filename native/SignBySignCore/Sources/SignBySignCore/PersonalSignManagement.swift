import Foundation

public enum PersonalSignDeleteError: Error, Equatable, Sendable {
    case notFound
    case invalidPhoto
    case metadataFailed
}

public enum PersonalSignDeleteOutcome: Equatable, Sendable {
    case deleted(activeSessionEnded: Bool, photoCleanupPending: Bool)
}

public struct DeletePersonalSign: Sendable {
    private let learning: any LearningRepository
    private let photos: any PersonalPhotoStoring

    public init(learning: any LearningRepository, photos: any PersonalPhotoStoring) {
        self.learning = learning
        self.photos = photos
    }

    public func execute(cardID: CardID) async throws -> PersonalSignDeleteOutcome {
        var snapshot: LearningSnapshot
        do { snapshot = try await learning.load() }
        catch { throw PersonalSignDeleteError.metadataFailed }
        guard let card = snapshot.personalCards.first(where: { $0.id == cardID }) else {
            throw PersonalSignDeleteError.notFound
        }
        guard case .personal(let photoName) = card.photo else {
            throw PersonalSignDeleteError.invalidPhoto
        }
        snapshot.personalCards.removeAll { $0.id == cardID }
        snapshot.progress.removeValue(forKey: cardID)
        let sessionEnded = snapshot.activeSession?.cardIDs.contains(cardID) == true
        if sessionEnded { snapshot.activeSession = nil }
        if snapshot.lastSummary?.reviewCardIDs.contains(cardID) == true {
            snapshot.lastSummary = nil
        }
        do { try await learning.replace(with: snapshot) }
        catch { throw PersonalSignDeleteError.metadataFailed }
        do {
            try await photos.deletePhoto(named: photoName)
            return .deleted(activeSessionEnded: sessionEnded, photoCleanupPending: false)
        } catch {
            // Metadata is already durable; next launch or an explicit retry removes the orphan.
            return .deleted(activeSessionEnded: sessionEnded, photoCleanupPending: true)
        }
    }
}

public struct CleanupOrphanedPersonalPhotos: Sendable {
    private let learning: any LearningRepository
    private let photos: any PersonalPhotoStoring

    public init(learning: any LearningRepository, photos: any PersonalPhotoStoring) {
        self.learning = learning
        self.photos = photos
    }

    public func execute() async throws {
        let snapshot = try await learning.load()
        let names = Set(snapshot.personalCards.compactMap { card -> String? in
            guard case .personal(let name) = card.photo else { return nil }
            return name
        })
        try await photos.cleanupOrphanedPhotos(keeping: names)
    }
}

public enum PersonalSignEditError: Error, Equatable, Sendable {
    case notFound
    case missingMeaning
    case meaningTooLong
    case placeTooLong
    case noteTooLong
    case metadataFailed
}

public struct PersonalSignEditInput: Equatable, Sendable {
    public var meaning: String
    public var place: String
    public var note: String

    public init(meaning: String, place: String = "", note: String = "") {
        self.meaning = meaning
        self.place = place
        self.note = note
    }
}

public struct EditPersonalSign: Sendable {
    private let learning: any LearningRepository

    public init(learning: any LearningRepository) { self.learning = learning }

    public func execute(cardID: CardID, language: AppLanguage,
                        input: PersonalSignEditInput) async throws -> SignCard {
        let meaning = input.meaning.trimmingCharacters(in: .whitespacesAndNewlines)
        let place = input.place.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = input.note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !meaning.isEmpty else { throw PersonalSignEditError.missingMeaning }
        guard meaning.count <= 120 else { throw PersonalSignEditError.meaningTooLong }
        guard place.count <= 80 else { throw PersonalSignEditError.placeTooLong }
        guard note.count <= 240 else { throw PersonalSignEditError.noteTooLong }

        var snapshot: LearningSnapshot
        do { snapshot = try await learning.load() }
        catch { throw PersonalSignEditError.metadataFailed }
        guard let index = snapshot.personalCards.firstIndex(where: { $0.id == cardID }),
              snapshot.personalCards[index].source == .personal else {
            throw PersonalSignEditError.notFound
        }
        let original = snapshot.personalCards[index]
        var meanings = original.meanings
        meanings[language] = LocalizedMeaning(meaning: meaning, context: "",
                                             status: .userConfirmed)
        var places = original.places ?? [:]
        if place.isEmpty { places.removeValue(forKey: language) }
        else { places[language] = place }
        var notes = original.notes ?? [:]
        if note.isEmpty { notes.removeValue(forKey: language) }
        else { notes[language] = note }
        let updated = SignCard(
            id: original.id, korean: original.korean, category: original.category,
            photo: original.photo, audio: original.audio, meanings: meanings,
            source: original.source, ordinal: original.ordinal,
            places: places.isEmpty ? nil : places, notes: notes.isEmpty ? nil : notes,
            createdAt: original.createdAt
        )
        snapshot.personalCards[index] = updated
        do { try await learning.replace(with: snapshot) }
        catch { throw PersonalSignEditError.metadataFailed }
        return updated
    }
}
