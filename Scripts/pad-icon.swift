import AppKit
import Foundation

/// Scale icon artwork into a transparent 1024 canvas so Dock size matches system icons.
/// Edge-to-edge artwork looks oversized next to apps with standard margins.

let args = CommandLine.arguments
guard args.count >= 3 else {
    fputs("usage: pad-icon.swift <src.png> <dst.png> [scale=0.82]\n", stderr)
    exit(1)
}

let srcPath = args[1]
let dstPath = args[2]
let scale = args.count >= 4 ? (CGFloat(Double(args[3]) ?? 0.82)) : 0.82

guard let src = NSImage(contentsOfFile: srcPath) else {
    fputs("failed to load \(srcPath)\n", stderr)
    exit(1)
}

let canvasSize: CGFloat = 1024
let artSize = canvasSize * scale
let origin = NSPoint(
    x: (canvasSize - artSize) / 2,
    y: (canvasSize - artSize) / 2
)

let imageRep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(canvasSize),
    pixelsHigh: Int(canvasSize),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!
imageRep.size = NSSize(width: canvasSize, height: canvasSize)

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: imageRep)
NSGraphicsContext.current?.imageInterpolation = .high

NSColor.clear.setFill()
NSBezierPath(rect: NSRect(x: 0, y: 0, width: canvasSize, height: canvasSize)).fill()

src.draw(
    in: NSRect(origin: origin, size: NSSize(width: artSize, height: artSize)),
    from: .zero,
    operation: .sourceOver,
    fraction: 1.0,
    respectFlipped: false,
    hints: [.interpolation: NSImageInterpolation.high]
)

NSGraphicsContext.restoreGraphicsState()

guard let png = imageRep.representation(using: .png, properties: [:]) else {
    fputs("png encode failed\n", stderr)
    exit(1)
}

do {
    try png.write(to: URL(fileURLWithPath: dstPath))
    print("wrote \(dstPath) (scale \(scale))")
} catch {
    fputs("write failed: \(error)\n", stderr)
    exit(1)
}
