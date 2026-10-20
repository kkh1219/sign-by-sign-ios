import AVFoundation
import SignBySignCore
import UIKit

final class SystemCameraAccess: CameraAccessProviding {
    func isAvailable() -> Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        UIImagePickerController.isSourceTypeAvailable(.camera)
        #endif
    }

    func authorizationStatus() -> CameraPermission {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: .authorized
        case .notDetermined: .notDetermined
        case .denied: .denied
        case .restricted: .restricted
        @unknown default: .denied
        }
    }

    func requestAccess() async -> Bool {
        await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .video) { granted in
                continuation.resume(returning: granted)
            }
        }
    }
}
