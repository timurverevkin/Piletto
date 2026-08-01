import Foundation

struct LibraryDocument: Codable, Equatable {
    var version: Int
    var palettes: [PaletteRecord]
    var lastSampledID: UUID?

    static let currentVersion = 1

    static func empty(defaultPaletteName: String) -> LibraryDocument {
        LibraryDocument(
            version: currentVersion,
            palettes: [PaletteRecord(name: defaultPaletteName, sortOrder: 0)],
            lastSampledID: nil
        )
    }
}
