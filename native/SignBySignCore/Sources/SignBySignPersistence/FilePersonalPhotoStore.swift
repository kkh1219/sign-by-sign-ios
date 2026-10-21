import Foundation
import SignBySignCore

public enum PhotoStoreError: Error, Equatable, Sendable {
    case invalidName
    case alreadyExists
    case missingDraft
}

public actor FilePersonalPhotoStore: PersonalPhotoStoring {
    private let rootURL: URL
    private var files: FileManager { .default }

    public init(rootURL: URL) {
        self.rootURL = rootURL
    }

    public func stage(_ data: Data, named name: String) throws {
        try validate(name)
        let destination = draftURL(named: name)
        try files.createDirectory(at: destination.deletingLastPathComponent(),
                                  withIntermediateDirectories: true)
        guard !files.fileExists(atPath: destination.path),
              !files.fileExists(atPath: photoURL(named: name).path) else {
            throw PhotoStoreError.alreadyExists
        }
        try data.write(to: destination, options: .atomic)
    }

    public func commitDraft(named name: String) throws {
        try validate(name)
        let source = draftURL(named: name)
        let destination = photoURL(named: name)
        guard files.fileExists(atPath: source.path) else { throw PhotoStoreError.missingDraft }
        guard !files.fileExists(atPath: destination.path) else { throw PhotoStoreError.alreadyExists }
        try files.createDirectory(at: destination.deletingLastPathComponent(),
                                  withIntermediateDirectories: true)
        try files.moveItem(at: source, to: destination)
    }

    public func restoreDraft(named name: String) throws {
        try validate(name)
        let source = photoURL(named: name)
        let destination = draftURL(named: name)
        guard files.fileExists(atPath: source.path) else { throw PhotoStoreError.missingDraft }
        guard !files.fileExists(atPath: destination.path) else { throw PhotoStoreError.alreadyExists }
        try files.createDirectory(at: destination.deletingLastPathComponent(),
                                  withIntermediateDirectories: true)
        try files.moveItem(at: source, to: destination)
    }

    public func discardDraft(named name: String) throws {
        try validate(name)
        let url = draftURL(named: name)
        if files.fileExists(atPath: url.path) { try files.removeItem(at: url) }
    }

    public func deletePhoto(named name: String) throws {
        try validate(name)
        let url = photoURL(named: name)
        if files.fileExists(atPath: url.path) { try files.removeItem(at: url) }
    }

    public func cleanupOrphanedPhotos(keeping names: Set<String>) throws {
        let directory = rootURL.appendingPathComponent("photos", isDirectory: true)
        guard files.fileExists(atPath: directory.path) else { return }
        for url in try files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
            if !names.contains(url.lastPathComponent) {
                try files.removeItem(at: url)
            }
        }
    }

    public func draftURL(named name: String) -> URL {
        rootURL.appendingPathComponent("drafts", isDirectory: true).appendingPathComponent(name)
    }

    public func photoURL(named name: String) -> URL {
        rootURL.appendingPathComponent("photos", isDirectory: true).appendingPathComponent(name)
    }

    public func cleanupAbandonedDrafts() throws {
        let directory = rootURL.appendingPathComponent("drafts", isDirectory: true)
        guard files.fileExists(atPath: directory.path) else { return }
        for url in try files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
            try files.removeItem(at: url)
        }
    }

    private func validate(_ name: String) throws {
        guard name.hasSuffix(".jpg"),
              UUID(uuidString: String(name.dropLast(4))) != nil,
              !name.contains("/") && !name.contains("\\") else {
            throw PhotoStoreError.invalidName
        }
    }
}
