import AppKit
import CoreGraphics
import Foundation

enum ImagePaletteError: LocalizedError {
    case unreadableImage
    case noPixels
    case cancelled

    var errorDescription: String? {
        switch self {
        case .unreadableImage:
            L10n.t("image_palette_error_unreadable")
        case .noPixels:
            L10n.t("image_palette_error_empty")
        case .cancelled:
            L10n.t("image_palette_error_cancelled")
        }
    }
}

enum ImagePaletteService {
    private static let maxLongSide = 120
    private static let clusterCount = 6
    private static let iterations = 10
    private static let alphaThreshold: UInt8 = 24

    static func extractPalette(
        from image: NSImage,
        suggestedName: String
    ) async throws -> AssociationPaletteDraft {
        try Task.checkCancellation()

        guard let cgImage = cgImage(from: image) else {
            throw ImagePaletteError.unreadableImage
        }

        let draft = try await Task.detached(priority: .userInitiated) {
            try Self.cluster(cgImage: cgImage, suggestedName: suggestedName)
        }.value

        try Task.checkCancellation()
        return draft
    }

    static func extractPalette(from url: URL) async throws -> AssociationPaletteDraft {
        guard let image = NSImage(contentsOf: url) else {
            throw ImagePaletteError.unreadableImage
        }
        let name = url.deletingPathExtension().lastPathComponent
        return try await extractPalette(from: image, suggestedName: name)
    }

    // MARK: - Pipeline

    private nonisolated static func cluster(
        cgImage: CGImage,
        suggestedName: String
    ) throws -> AssociationPaletteDraft {
        try Task.checkCancellation()

        let scaled = downsample(cgImage, maxLongSide: maxLongSide) ?? cgImage
        var pixels = readOpaquePixels(from: scaled)
        guard !pixels.isEmpty else { throw ImagePaletteError.noPixels }

        try Task.checkCancellation()

        let filtered = filterExtremes(pixels)
        if filtered.count >= clusterCount {
            pixels = filtered
        }

        let k = min(clusterCount, pixels.count)
        var centroids = seedCentroids(from: pixels, k: k)

        var assignments = [Int](repeating: 0, count: pixels.count)
        for _ in 0..<iterations {
            try Task.checkCancellation()
            assign(pixels: pixels, centroids: centroids, into: &assignments)
            let next = recomputeCentroids(pixels: pixels, assignments: assignments, k: k)
            if centroidsAlmostEqual(centroids, next) { break }
            centroids = next
        }

        var weighted: [(color: RGB, weight: Int)] = []
        weighted.reserveCapacity(k)
        for i in 0..<k {
            let weight = assignments.reduce(0) { $0 + ($1 == i ? 1 : 0) }
            guard weight > 0 else { continue }
            weighted.append((centroids[i], weight))
        }
        weighted.sort { $0.weight > $1.weight }

        let colors: [AssociationColorDraft] = weighted.map { entry in
            let r = Double(entry.color.r) / 255
            let g = Double(entry.color.g) / 255
            let b = Double(entry.color.b) / 255
            let hex = ColorConversion.hex(red: r, green: g, blue: b)
            return AssociationColorDraft(
                name: hex,
                hex: hex,
                red: r,
                green: g,
                blue: b
            )
        }

        guard !colors.isEmpty else { throw ImagePaletteError.noPixels }

        let name = suggestedName.trimmingCharacters(in: .whitespacesAndNewlines)
        return AssociationPaletteDraft(
            name: name.isEmpty ? "Image" : name,
            colors: colors,
            association: name.isEmpty ? "Image" : name
        )
    }

    // MARK: - Image helpers

    private static func cgImage(from image: NSImage) -> CGImage? {
        var rect = NSRect(origin: .zero, size: image.size)
        if let cg = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) {
            return cg
        }
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.cgImage
    }

    private nonisolated static func downsample(_ image: CGImage, maxLongSide: Int) -> CGImage? {
        let width = image.width
        let height = image.height
        let longest = max(width, height)
        guard longest > maxLongSide else { return image }

        let scale = CGFloat(maxLongSide) / CGFloat(longest)
        let targetW = max(1, Int((CGFloat(width) * scale).rounded()))
        let targetH = max(1, Int((CGFloat(height) * scale).rounded()))

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: targetW,
            height: targetH,
            bitsPerComponent: 8,
            bytesPerRow: targetW * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))
        return context.makeImage()
    }

    private nonisolated static func readOpaquePixels(from image: CGImage) -> [RGB] {
        let width = image.width
        let height = image.height
        let bytesPerRow = width * 4
        var data = [UInt8](repeating: 0, count: height * bytesPerRow)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let context = CGContext(
            data: &data,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return [] }

        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        var pixels: [RGB] = []
        pixels.reserveCapacity(width * height / 2)

        for i in stride(from: 0, to: data.count, by: 4) {
            let a = data[i + 3]
            guard a >= alphaThreshold else { continue }

            // Un-premultiply
            let r = UInt8(min(255, Int(data[i]) * 255 / Int(a)))
            let g = UInt8(min(255, Int(data[i + 1]) * 255 / Int(a)))
            let b = UInt8(min(255, Int(data[i + 2]) * 255 / Int(a)))
            pixels.append(RGB(r: r, g: g, b: b))
        }
        return pixels
    }

    /// Drop near-pure white/black when other colors exist, so clusters aren't wasted on paper/backdrop.
    private nonisolated static func filterExtremes(_ pixels: [RGB]) -> [RGB] {
        pixels.filter { pixel in
            let maxC = max(pixel.r, pixel.g, pixel.b)
            let minC = min(pixel.r, pixel.g, pixel.b)
            let isNearWhite = minC > 245
            let isNearBlack = maxC < 12
            return !isNearWhite && !isNearBlack
        }
    }

    // MARK: - K-means

    private nonisolated static func seedCentroids(from pixels: [RGB], k: Int) -> [RGB] {
        var centroids: [RGB] = []
        centroids.reserveCapacity(k)

        // First: mean of all pixels for stability, then farthest-point sampling.
        let mean = average(pixels)
        centroids.append(mean)

        while centroids.count < k {
            var best: RGB = pixels[0]
            var bestDist = -1
            // Sample stride for speed on larger pixel sets
            let strideStep = max(1, pixels.count / 2000)
            var i = 0
            while i < pixels.count {
                let p = pixels[i]
                let dist = centroids.map { squaredDistance(p, $0) }.min() ?? 0
                if dist > bestDist {
                    bestDist = dist
                    best = p
                }
                i += strideStep
            }
            centroids.append(best)
        }
        return centroids
    }

    private nonisolated static func assign(
        pixels: [RGB],
        centroids: [RGB],
        into assignments: inout [Int]
    ) {
        for i in pixels.indices {
            var best = 0
            var bestDist = Int.max
            for (ci, c) in centroids.enumerated() {
                let d = squaredDistance(pixels[i], c)
                if d < bestDist {
                    bestDist = d
                    best = ci
                }
            }
            assignments[i] = best
        }
    }

    private nonisolated static func recomputeCentroids(
        pixels: [RGB],
        assignments: [Int],
        k: Int
    ) -> [RGB] {
        var sums = Array(repeating: (r: 0, g: 0, b: 0, n: 0), count: k)

        for (i, pixel) in pixels.enumerated() {
            let a = assignments[i]
            sums[a].r += Int(pixel.r)
            sums[a].g += Int(pixel.g)
            sums[a].b += Int(pixel.b)
            sums[a].n += 1
        }

        return sums.map { sum in
            guard sum.n > 0 else { return RGB(r: 128, g: 128, b: 128) }
            return RGB(
                r: UInt8(sum.r / sum.n),
                g: UInt8(sum.g / sum.n),
                b: UInt8(sum.b / sum.n)
            )
        }
    }

    private nonisolated static func centroidsAlmostEqual(_ a: [RGB], _ b: [RGB]) -> Bool {
        guard a.count == b.count else { return false }
        for i in a.indices {
            if squaredDistance(a[i], b[i]) > 9 { return false }
        }
        return true
    }

    private nonisolated static func average(_ pixels: [RGB]) -> RGB {
        var r = 0, g = 0, b = 0
        for p in pixels {
            r += Int(p.r)
            g += Int(p.g)
            b += Int(p.b)
        }
        let n = max(1, pixels.count)
        return RGB(r: UInt8(r / n), g: UInt8(g / n), b: UInt8(b / n))
    }

    private nonisolated static func squaredDistance(_ a: RGB, _ b: RGB) -> Int {
        let dr = Int(a.r) - Int(b.r)
        let dg = Int(a.g) - Int(b.g)
        let db = Int(a.b) - Int(b.b)
        return dr * dr + dg * dg + db * db
    }
}

private struct RGB: Equatable, Sendable {
    var r: UInt8
    var g: UInt8
    var b: UInt8
}
