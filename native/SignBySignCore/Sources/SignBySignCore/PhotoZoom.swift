import Foundation

public struct PhotoViewport: Equatable, Sendable {
    public let width: Double
    public let height: Double
    public let imageWidth: Double
    public let imageHeight: Double

    public init(width: Double, height: Double, imageWidth: Double, imageHeight: Double) {
        self.width = width
        self.height = height
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
    }

    fileprivate func panLimit(at scale: Double) -> (x: Double, y: Double) {
        guard width.isFinite, height.isFinite, imageWidth.isFinite, imageHeight.isFinite,
              width > 0, height > 0, imageWidth > 0, imageHeight > 0 else { return (0, 0) }
        let fit = min(width / imageWidth, height / imageHeight)
        return (max(0, (imageWidth * fit * scale - width) / 2),
                max(0, (imageHeight * fit * scale - height) / 2))
    }
}

public struct PhotoZoomState: Equatable, Sendable {
    public let scale: Double
    public let x: Double
    public let y: Double

    public init(scale: Double = 1, x: Double = 0, y: Double = 0) {
        self.scale = scale
        self.x = x
        self.y = y
    }

    public func zoom(to requestedScale: Double, in viewport: PhotoViewport) -> PhotoZoomState {
        guard requestedScale.isFinite else { return self }
        let nextScale = min(5, max(1, requestedScale))
        let limit = viewport.panLimit(at: nextScale)
        return PhotoZoomState(scale: nextScale,
                              x: min(limit.x, max(-limit.x, x)),
                              y: min(limit.y, max(-limit.y, y)))
    }

    public func pan(byX deltaX: Double, y deltaY: Double,
                    in viewport: PhotoViewport) -> PhotoZoomState {
        guard deltaX.isFinite, deltaY.isFinite else { return self }
        let limit = viewport.panLimit(at: scale)
        return PhotoZoomState(scale: scale,
                              x: min(limit.x, max(-limit.x, x + deltaX)),
                              y: min(limit.y, max(-limit.y, y + deltaY)))
    }
}
