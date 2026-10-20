import SignBySignCore
import UIKit

struct UIImagePhotoNormalizer: PhotoNormalizing {
    func normalize(_ data: Data) throws -> Data {
        guard !data.isEmpty, data.count <= 40 * 1024 * 1024,
              let image = UIImage(data: data),
              let source = image.cgImage,
              source.width > 0, source.height > 0,
              source.width <= 12_000, source.height <= 12_000 else {
            throw PhotoPreparationError.invalidPhoto
        }
        let longest = max(image.size.width, image.size.height)
        guard longest > 0 else { throw PhotoPreparationError.invalidPhoto }
        let ratio = min(1, 1_600 / longest)
        let size = CGSize(width: max(1, (image.size.width * ratio).rounded()),
                          height: max(1, (image.size.height * ratio).rounded()))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let jpeg = UIGraphicsImageRenderer(size: size, format: format)
            .jpegData(withCompressionQuality: 0.82) { context in
                UIColor.white.setFill()
                context.cgContext.fill(CGRect(origin: .zero, size: size))
                image.draw(in: CGRect(origin: .zero, size: size))
            }
        guard !jpeg.isEmpty, jpeg.count <= 8 * 1024 * 1024 else {
            throw PhotoPreparationError.photoTooLarge
        }
        return jpeg
    }
}
