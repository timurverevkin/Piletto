import Foundation

enum ColorFormat: String, CaseIterable, Identifiable, Codable {
    case hex
    case rgb
    case hsb
    case hsl
    case cmyk
    case lab

    var id: String { rawValue }

    var localizationKey: String {
        switch self {
        case .hex: "format_hex"
        case .rgb: "format_rgb"
        case .hsb: "format_hsb"
        case .hsl: "format_hsl"
        case .cmyk: "format_cmyk"
        case .lab: "format_lab"
        }
    }

    var copyLabelKey: String {
        switch self {
        case .hex: "copy_hex"
        case .rgb: "copy_rgb"
        case .hsb: "copy_hsb"
        case .hsl: "copy_hsl"
        case .cmyk: "copy_cmyk"
        case .lab: "copy_lab"
        }
    }
}
