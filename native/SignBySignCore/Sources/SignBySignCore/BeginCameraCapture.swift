import Foundation

public enum CameraPermission: Sendable {
    case authorized, notDetermined, denied, restricted
}

@MainActor
public protocol CameraAccessProviding: AnyObject {
    func isAvailable() -> Bool
    func authorizationStatus() -> CameraPermission
    func requestAccess() async -> Bool
}

public enum CameraStartOutcome: Equatable, Sendable {
    case ready, unavailable, denied
}

@MainActor
public struct BeginCameraCapture {
    private let access: any CameraAccessProviding

    public init(access: any CameraAccessProviding) { self.access = access }

    public func execute() async -> CameraStartOutcome {
        guard access.isAvailable() else { return .unavailable }
        switch access.authorizationStatus() {
        case .authorized: return .ready
        case .denied, .restricted: return .denied
        case .notDetermined:
            return await access.requestAccess() ? .ready : .denied
        }
    }
}

public enum CapturePhotoSource: Sendable { case camera, library }

public struct CapturePhotoPreview: Sendable {
    public let data: Data
    public let source: CapturePhotoSource
}

public enum CapturePhotoError: Error, Equatable, Sendable { case emptyPhoto }

public struct CapturePhotoFlow: Sendable {
    public private(set) var preview: CapturePhotoPreview?

    public init() {}

    public mutating func accept(_ data: Data, source: CapturePhotoSource) throws {
        guard !data.isEmpty else { throw CapturePhotoError.emptyPhoto }
        preview = CapturePhotoPreview(data: data, source: source)
    }

    public mutating func discard() { preview = nil }
}
