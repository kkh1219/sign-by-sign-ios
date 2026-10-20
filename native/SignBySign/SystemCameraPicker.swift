import SwiftUI
import UIKit

struct SystemCameraPicker: UIViewControllerRepresentable {
    let onPhoto: (Data) -> Void
    let onFailure: () -> Void
    let onCancel: () -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onPhoto: onPhoto, onFailure: onFailure, onCancel: onCancel)
    }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onPhoto: (Data) -> Void
        let onFailure: () -> Void
        let onCancel: () -> Void

        init(onPhoto: @escaping (Data) -> Void, onFailure: @escaping () -> Void,
             onCancel: @escaping () -> Void) {
            self.onPhoto = onPhoto
            self.onFailure = onFailure
            self.onCancel = onCancel
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            guard let image = info[.originalImage] as? UIImage,
                  let data = image.jpegData(compressionQuality: 0.9) else {
                onFailure()
                return
            }
            onPhoto(data)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onCancel()
        }
    }
}
