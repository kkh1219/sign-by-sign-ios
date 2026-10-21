import Foundation

public enum PhotoPreparationError: Error, Equatable, Sendable {
    case invalidPhoto
    case photoTooLarge
}

public protocol PhotoNormalizing: Sendable {
    func normalize(_ data: Data) throws -> Data
}

public protocol PersonalPhotoStoring: Sendable {
    func stage(_ data: Data, named name: String) async throws
    func commitDraft(named name: String) async throws
    func restoreDraft(named name: String) async throws
    func discardDraft(named name: String) async throws
    func deletePhoto(named name: String) async throws
    func cleanupOrphanedPhotos(keeping names: Set<String>) async throws
    func draftURL(named name: String) async -> URL
    func photoURL(named name: String) async -> URL
    func cleanupAbandonedDrafts() async throws
}

public struct PersonalPhotoDraft: Sendable {
    public let fileName: String
    public let previewData: Data

    public init(fileName: String, previewData: Data) {
        self.fileName = fileName
        self.previewData = previewData
    }
}

public struct PreparePersonalPhoto: Sendable {
    private let normalizer: any PhotoNormalizing
    private let storage: any PersonalPhotoStoring
    private let idGenerator: any IDGenerator

    public init(normalizer: any PhotoNormalizing, storage: any PersonalPhotoStoring,
                idGenerator: any IDGenerator) {
        self.normalizer = normalizer
        self.storage = storage
        self.idGenerator = idGenerator
    }

    public func execute(_ original: Data) async throws -> PersonalPhotoDraft {
        let normalizer = self.normalizer
        let normalized = try await Task.detached(priority: .userInitiated) {
            try normalizer.normalize(original)
        }.value
        guard !normalized.isEmpty else { throw PhotoPreparationError.invalidPhoto }
        let fileName = idGenerator.newID().uuidString.lowercased() + ".jpg"
        try await storage.stage(normalized, named: fileName)
        return PersonalPhotoDraft(fileName: fileName, previewData: normalized)
    }

    public func discard(_ draft: PersonalPhotoDraft) async throws {
        try await storage.discardDraft(named: draft.fileName)
    }
}

public struct LoadPersonalSigns: Sendable {
    private let learning: any LearningRepository
    public init(learning: any LearningRepository) { self.learning = learning }
    public func execute() async throws -> [SignCard] {
        try await learning.load().personalCards
    }
}
