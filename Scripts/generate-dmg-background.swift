#!/usr/bin/env swift
import AppKit
import Foundation

/// Renders a Piletto DMG background matching the lilac eyedropper icon palette.
let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("usage: generate-dmg-background.swift <output.png>\n", stderr)
    exit(1)
}
let outURL = URL(fileURLWithPath: args[1])

// Logical DMG window size (points). Export @2x for Retina Finder.
let width = 1440.0
let height = 920.0

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(width),
    pixelsHigh: Int(height),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    fputs("failed to create bitmap\n", stderr)
    exit(1)
}
rep.size = NSSize(width: width, height: height)

NSGraphicsContext.saveGraphicsState()
guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else {
    fputs("failed to create graphics context\n", stderr)
    exit(1)
}
NSGraphicsContext.current = ctx
let cg = ctx.cgContext

let lilacTop = NSColor(srgbRed: 0.93, green: 0.78, blue: 0.92, alpha: 1)      // ~#EEC7EB
let lilacBottom = NSColor(srgbRed: 0.78, green: 0.58, blue: 0.88, alpha: 1)   // ~#C794E0
let ink = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.92)
let soft = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.22)

// Background gradient
let colors = [lilacTop.cgColor, lilacBottom.cgColor] as CFArray
let space = CGColorSpaceCreateDeviceRGB()
if let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) {
    cg.drawLinearGradient(
        gradient,
        start: CGPoint(x: 0, y: height),
        end: CGPoint(x: width, y: 0),
        options: []
    )
}

// Soft geometric mesh (triangles / perspective lines)
cg.setStrokeColor(NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.14).cgColor)
cg.setLineWidth(1.5)
let step: CGFloat = 72
for x in stride(from: CGFloat(-height), through: width + height, by: step) {
    cg.move(to: CGPoint(x: x, y: 0))
    cg.addLine(to: CGPoint(x: x + height * 0.55, y: height))
}
for x in stride(from: CGFloat(-height), through: width + height, by: step) {
    cg.move(to: CGPoint(x: x, y: height))
    cg.addLine(to: CGPoint(x: x + height * 0.55, y: 0))
}
cg.strokePath()

// Title
let title = "Piletto" as NSString
let titleAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 54, weight: .semibold),
    .foregroundColor: ink
]
let titleSize = title.size(withAttributes: titleAttrs)
title.draw(
    at: NSPoint(x: (width - titleSize.width) / 2, y: height - 150),
    withAttributes: titleAttrs
)

let subtitle = "Color, sampled." as NSString
let subAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 22, weight: .medium),
    .foregroundColor: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.72)
]
let subSize = subtitle.size(withAttributes: subAttrs)
subtitle.draw(
    at: NSPoint(x: (width - subSize.width) / 2, y: height - 190),
    withAttributes: subAttrs
)

// Arrow (left → right), centered between icon slots
let arrowY = height * 0.48
let arrowStartX = width * 0.42
let arrowEndX = width * 0.58
cg.setStrokeColor(ink.cgColor)
cg.setFillColor(ink.cgColor)
cg.setLineWidth(10)
cg.setLineCap(.round)
cg.setLineJoin(.round)

let path = CGMutablePath()
path.move(to: CGPoint(x: arrowStartX, y: arrowY))
path.addCurve(
    to: CGPoint(x: arrowEndX, y: arrowY),
    control1: CGPoint(x: arrowStartX + 70, y: arrowY + 36),
    control2: CGPoint(x: arrowEndX - 70, y: arrowY - 36)
)
cg.addPath(path)
cg.strokePath()

// Arrow head
let head = CGMutablePath()
head.move(to: CGPoint(x: arrowEndX - 28, y: arrowY + 22))
head.addLine(to: CGPoint(x: arrowEndX + 4, y: arrowY))
head.addLine(to: CGPoint(x: arrowEndX - 28, y: arrowY - 22))
cg.addPath(head)
cg.setLineWidth(10)
cg.strokePath()

// Caption under arrow
let caption = "Drag to Applications" as NSString
let captionAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 28, weight: .medium),
    .foregroundColor: ink
]
let captionSize = caption.size(withAttributes: captionAttrs)
caption.draw(
    at: NSPoint(x: (width - captionSize.width) / 2, y: arrowY - 78),
    withAttributes: captionAttrs
)

// Dashed Applications placeholder (right slot) — icons sit on top at Finder positions
let appsCenter = CGPoint(x: width * 0.72, y: height * 0.46)
let box: CGFloat = 168
let appsRect = CGRect(
    x: appsCenter.x - box / 2,
    y: appsCenter.y - box / 2,
    width: box,
    height: box
)
let appsPath = CGPath(
    roundedRect: appsRect,
    cornerWidth: 36,
    cornerHeight: 36,
    transform: nil
)
cg.setStrokeColor(soft.cgColor)
cg.setLineWidth(5)
cg.setLineDash(phase: 0, lengths: [14, 10])
cg.addPath(appsPath)
cg.strokePath()
cg.setLineDash(phase: 0, lengths: [])

// Soft left slot hint (where .app lands)
let appCenter = CGPoint(x: width * 0.28, y: height * 0.46)
let leftRect = CGRect(
    x: appCenter.x - box / 2,
    y: appCenter.y - box / 2,
    width: box,
    height: box
)
cg.setStrokeColor(NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.10).cgColor)
cg.setLineWidth(4)
cg.setLineDash(phase: 0, lengths: [10, 10])
cg.addPath(
    CGPath(roundedRect: leftRect, cornerWidth: 36, cornerHeight: 36, transform: nil)
)
cg.strokePath()

NSGraphicsContext.restoreGraphicsState()

guard let data = rep.representation(using: .png, properties: [:]) else {
    fputs("failed to encode png\n", stderr)
    exit(1)
}
try data.write(to: outURL, options: .atomic)
print("Wrote \(outURL.path)")
