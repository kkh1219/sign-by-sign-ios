import AppKit

let size = 1024
let output = CommandLine.arguments.dropFirst().first ?? "native/SignBySign/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
guard let bitmapContext = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8,
    bytesPerRow: size * 4, space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
) else {
    fatalError("Unable to create RGB app icon")
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: bitmapContext, flipped: false)
let canvas = NSRect(x: 0, y: 0, width: size, height: size)
NSGradient(starting: NSColor(srgbRed: 1, green: 0.29, blue: 0.49, alpha: 1),
           ending: NSColor(srgbRed: 1, green: 0.64, blue: 0.54, alpha: 1))!
    .draw(in: canvas, angle: -30)

let sign = NSBezierPath(roundedRect: NSRect(x: 135, y: 178, width: 754, height: 668),
                        xRadius: 128, yRadius: 128)
NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.17).setFill()
sign.fill()

let font = NSFont(name: "AppleSDGothicNeo-Heavy", size: 590)
    ?? NSFont.systemFont(ofSize: 590, weight: .heavy)
let letter = NSAttributedString(string: "가", attributes: [
    .font: font, .foregroundColor: NSColor.white
])
let measured = letter.size()
letter.draw(at: NSPoint(x: (CGFloat(size) - measured.width) / 2,
                        y: (CGFloat(size) - measured.height) / 2 - 12))

NSGraphicsContext.current?.flushGraphics()
NSGraphicsContext.restoreGraphicsState()
guard let image = bitmapContext.makeImage(),
      let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
    fatalError("Unable to encode app icon")
}
try png.write(to: URL(fileURLWithPath: output), options: .atomic)
