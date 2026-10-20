import Foundation

public enum PersonalSignSaveError: Error, Equatable, Sendable {
    case invalidKorean
    case missingMeaning
    case missingCategory
    case koreanTooLong
    case meaningTooLong
    case placeTooLong
    case noteTooLong
    case duplicateID
    case photoFailed
    case metadataFailed
    case rollbackFailed
}

public struct SavePersonalSign: Sendable {
    private let learning: any LearningRepository
    private let catalog: any CatalogRepository
    private let photos: any PersonalPhotoStoring
    private let idGenerator: any IDGenerator
    private let clock: any Clock

    public init(learning: any LearningRepository, catalog: any CatalogRepository,
                photos: any PersonalPhotoStoring, idGenerator: any IDGenerator,
                clock: any Clock) {
        self.learning = learning
        self.catalog = catalog
        self.photos = photos
        self.idGenerator = idGenerator
        self.clock = clock
    }

    public func execute(draft: PersonalPhotoDraft, input: OfflineSignDraft,
                        language: AppLanguage, analysis: SignAnalysisResult?) async throws -> SignCard {
        let korean = input.korean.trimmingCharacters(in: .whitespacesAndNewlines)
        let meaning = input.meaning.trimmingCharacters(in: .whitespacesAndNewlines)
        let place = input.place.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = input.note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard korean.range(of: "[가-힣]", options: .regularExpression) != nil else {
            throw PersonalSignSaveError.invalidKorean
        }
        guard !meaning.isEmpty else { throw PersonalSignSaveError.missingMeaning }
        guard let category = input.category else { throw PersonalSignSaveError.missingCategory }
        guard korean.count <= 80 else { throw PersonalSignSaveError.koreanTooLong }
        guard meaning.count <= 120 else { throw PersonalSignSaveError.meaningTooLong }
        guard place.count <= 80 else { throw PersonalSignSaveError.placeTooLong }
        guard note.count <= 240 else { throw PersonalSignSaveError.noteTooLong }

        let id = "personal-" + idGenerator.newID().uuidString.lowercased()
        let bundled: [SignCard]
        var snapshot: LearningSnapshot
        do {
            bundled = try await catalog.loadBundledCards()
            snapshot = try await learning.load()
        } catch { throw PersonalSignSaveError.metadataFailed }
        guard !bundled.contains(where: { $0.id == id }),
              !snapshot.personalCards.contains(where: { $0.id == id }) else {
            throw PersonalSignSaveError.duplicateID
        }

        var meanings: [AppLanguage: LocalizedMeaning] = [:]
        for supported in AppLanguage.allCases {
            if supported == language {
                meanings[supported] = LocalizedMeaning(meaning: meaning, context: "",
                                                       status: .userConfirmed)
            } else if let analysis, analysis.found, analysis.korean == korean,
                      let suggestion = analysis.localized[supported],
                      !suggestion.meaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      suggestion.meaning.count <= 120, suggestion.context.count <= 240 {
                meanings[supported] = LocalizedMeaning(meaning: suggestion.meaning,
                                                       context: suggestion.context,
                                                       status: .aiDraft)
            } else {
                meanings[supported] = LocalizedMeaning(meaning: "", context: "", status: .missing)
            }
        }
        let card = SignCard(
            id: id, korean: korean, category: category,
            photo: .personal(draft.fileName), audio: .synthesizedKorean,
            meanings: meanings, source: .personal, ordinal: nil,
            places: place.isEmpty ? nil : [language: place],
            notes: note.isEmpty ? nil : [language: note],
            createdAt: clock.now()
        )
        do { try await photos.commitDraft(named: draft.fileName) }
        catch { throw PersonalSignSaveError.photoFailed }
        snapshot.personalCards.append(card)
        do { try await learning.replace(with: snapshot) }
        catch {
            do { try await photos.restoreDraft(named: draft.fileName) }
            catch {
                try? await photos.deletePhoto(named: draft.fileName)
                throw PersonalSignSaveError.rollbackFailed
            }
            throw PersonalSignSaveError.metadataFailed
        }
        return card
    }
}
