import AppKit
import Foundation

enum ColorConversion {
    static func components(from color: NSColor) -> (r: Double, g: Double, b: Double, a: Double, hex: String) {
        // NSColorSampler can return colors outside RGB spaces; never touch redComponent on those.
        if let rgb = color.usingColorSpace(.sRGB)
            ?? color.usingColorSpace(.deviceRGB)
            ?? color.usingColorSpace(.genericRGB) {
            let r = Double(rgb.redComponent)
            let g = Double(rgb.greenComponent)
            let b = Double(rgb.blueComponent)
            let a = Double(rgb.alphaComponent)
            return (r, g, b, a, hex(red: r, green: g, blue: b))
        }

        if let srgb = CGColorSpace(name: CGColorSpace.sRGB),
           let converted = color.cgColor.converted(to: srgb, intent: .defaultIntent, options: nil),
           let comps = converted.components,
           comps.count >= 3 {
            let r = Double(comps[0])
            let g = Double(comps[1])
            let b = Double(comps[2])
            let a = comps.count > 3 ? Double(comps[3]) : 1
            return (r, g, b, a, hex(red: r, green: g, blue: b))
        }

        return (0, 0, 0, 1, "#000000")
    }

    static func hex(red: Double, green: Double, blue: Double) -> String {
        let ri = Int((red * 255).rounded())
        let gi = Int((green * 255).rounded())
        let bi = Int((blue * 255).rounded())
        return String(format: "#%02X%02X%02X", ri, gi, bi)
    }

    static func rgb(fromHex raw: String) -> (r: Double, g: Double, b: Double)? {
        var hex = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if hex.hasPrefix("#") { hex.removeFirst() }
        guard hex.count == 6, let value = UInt32(hex, radix: 16) else { return nil }
        let r = Double((value >> 16) & 0xFF) / 255
        let g = Double((value >> 8) & 0xFF) / 255
        let b = Double(value & 0xFF) / 255
        return (r, g, b)
    }

    static func cmyk(for item: SwatchRecord) -> CMYKValues {
        ICCProfileService.convertRGBToCMYK(red: item.red, green: item.green, blue: item.blue)
    }

    static func string(for item: SwatchRecord, format: ColorFormat) -> String {
        string(red: item.red, green: item.green, blue: item.blue, alpha: item.alpha, format: format)
    }

    static func string(
        red: Double,
        green: Double,
        blue: Double,
        alpha: Double = 1,
        format: ColorFormat
    ) -> String {
        switch format {
        case .hex:
            return hex(red: red, green: green, blue: blue)
        case .rgb:
            let r = Int((red * 255).rounded())
            let g = Int((green * 255).rounded())
            let b = Int((blue * 255).rounded())
            if alpha < 0.999 {
                return String(format: "rgba(%d, %d, %d, %.2f)", r, g, b, alpha)
            }
            return "rgb(\(r), \(g), \(b))"
        case .hsb:
            var h: CGFloat = 0
            var s: CGFloat = 0
            var b: CGFloat = 0
            var a: CGFloat = 0
            nsColor(red: red, green: green, blue: blue, alpha: alpha)
                .getHue(&h, saturation: &s, brightness: &b, alpha: &a)
            return String(
                format: "hsb(%.0f, %.0f%%, %.0f%%)",
                Double(h) * 360,
                Double(s) * 100,
                Double(b) * 100
            )
        case .hsl:
            let hsl = rgbToHSL(red: red, green: green, blue: blue)
            return String(
                format: "hsl(%.0f, %.0f%%, %.0f%%)",
                hsl.h * 360,
                hsl.s * 100,
                hsl.l * 100
            )
        case .cmyk:
            let cmyk = ICCProfileService.convertRGBToCMYK(red: red, green: green, blue: blue)
            return cmyk.formatted
        case .lab:
            let lab = rgbToLAB(red: red, green: green, blue: blue)
            return String(format: "lab(%.1f, %.1f, %.1f)", lab.l, lab.a, lab.b)
        }
    }

    private static func nsColor(red: Double, green: Double, blue: Double, alpha: Double) -> NSColor {
        NSColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }

    private static func rgbToHSL(red: Double, green: Double, blue: Double) -> (h: Double, s: Double, l: Double) {
        let maxC = max(red, green, blue)
        let minC = min(red, green, blue)
        let l = (maxC + minC) / 2
        guard maxC != minC else { return (0, 0, l) }

        let d = maxC - minC
        let s = l > 0.5 ? d / (2 - maxC - minC) : d / (maxC + minC)
        var h: Double
        switch maxC {
        case red: h = (green - blue) / d + (green < blue ? 6 : 0)
        case green: h = (blue - red) / d + 2
        default: h = (red - green) / d + 4
        }
        h /= 6
        return (h, s, l)
    }

    /// sRGB → D65 Lab (standard approximation).
    private static func rgbToLAB(red: Double, green: Double, blue: Double) -> (l: Double, a: Double, b: Double) {
        func linearize(_ c: Double) -> Double {
            c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        let r = linearize(red)
        let g = linearize(green)
        let b = linearize(blue)

        var x = r * 0.4124564 + g * 0.3575761 + b * 0.1804375
        var y = r * 0.2126729 + g * 0.7151522 + b * 0.0721750
        var z = r * 0.0193339 + g * 0.1191920 + b * 0.9503041

        // D65 reference white
        x /= 0.95047
        y /= 1.00000
        z /= 1.08883

        func f(_ t: Double) -> Double {
            t > 0.008856 ? cbrt(t) : (7.787 * t) + 16 / 116
        }

        let fx = f(x)
        let fy = f(y)
        let fz = f(z)

        return (
            (116 * fy) - 16,
            500 * (fx - fy),
            200 * (fy - fz)
        )
    }
}
