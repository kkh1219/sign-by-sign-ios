import Foundation
import SignBySignCore

public enum PersistenceError: Error, Equatable, Sendable {
    case corruptSnapshot
    case corruptPreferences
    case unsupportedSchema(Int)
    case storageUnavailable
}

/// The adapter must either commit all bytes or leave the old file unchanged.
public protocol SnapshotDataStore: Sendable {
    func read() throws -> Data?
    func writeAtomically(_ data: Data) throws
}

public struct FileSnapshotDataStore: SnapshotDataStore {
    private let url: URL

    public init(url: URL) { self.url = url }

    public func read() throws -> Data? {
        do {
            return try Data(contentsOf: url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        }
    }

    public func writeAtomically(_ data: Data) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try data.write(to: url, options: .atomic)
    }
}

public actor FileLearningRepository: LearningRepository {
    public static let currentSchemaVersion = 1

    private let store: any SnapshotDataStore
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(store: any SnapshotDataStore) { self.store = store }

    public func load() async throws -> LearningSnapshot {
        guard let data = try store.read() else { return LearningSnapshot() }
        return try decode(data)
    }

    public func replace(with snapshot: LearningSnapshot) async throws {
        // A damaged or newer file must never be silently replaced by an empty or stale snapshot.
        if let existing = try store.read() { _ = try decode(existing) }
        do {
            let data = try encoder.encode(Envelope(schemaVersion: Self.currentSchemaVersion, snapshot: snapshot))
            _ = try decode(data)
            try store.writeAtomically(data)
        } catch let error as PersistenceError {
            throw error
        } catch is EncodingError {
            throw PersistenceError.corruptSnapshot
        }
    }

    private func decode(_ data: Data) throws -> LearningSnapshot {
        let header: EnvelopeHeader
        do {
            header = try decoder.decode(EnvelopeHeader.self, from: data)
        } catch {
            throw PersistenceError.corruptSnapshot
        }
        guard header.schemaVersion == Self.currentSchemaVersion else {
            throw PersistenceError.unsupportedSchema(header.schemaVersion)
        }
        let envelope: Envelope
        do {
            envelope = try decoder.decode(Envelope.self, from: data)
        } catch {
            throw PersistenceError.corruptSnapshot
        }
        return envelope.snapshot
    }

    private struct EnvelopeHeader: Decodable { let schemaVersion: Int }

    private struct Envelope: Codable {
        let schemaVersion: Int
        let snapshot: LearningSnapshot
    }
}
