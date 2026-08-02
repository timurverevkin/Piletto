import AppKit
import Foundation
import Observation

/// Source of truth: `~/Documents/Piletto/library.json`
@Observable
@MainActor
final class LibraryStore {
    private(set) var document: LibraryDocument
    private(set) var folderURL: URL
    private(set) var libraryFileURL: URL
    private(set) var lastError: String?
    private(set) var didLoad = false

    private var saveTask: Task<Void, Never>?
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let folder = docs.appendingPathComponent("Piletto", isDirectory: true)
        folderURL = folder
        libraryFileURL = folder.appendingPathComponent("library.json")
        document = .empty(defaultPaletteName: L10n.string("default_palette"))
    }

    var palettes: [PaletteRecord] {
        document.palettes.sorted { $0.sortOrder < $1.sortOrder }
    }

    var lastSampled: SwatchRecord? {
        guard let id = document.lastSampledID else {
            return allColors.sorted { $0.createdAt > $1.createdAt }.first
        }
        return allColors.first { $0.id == id }
    }

    var allColors: [SwatchRecord] {
        palettes.flatMap(\.sortedColors)
    }

    var recentColors: [SwatchRecord] {
        Array(allColors.sorted { $0.createdAt > $1.createdAt }.prefix(24))
    }

    var totalColorCount: Int { allColors.count }

    func colors(for filter: LibraryFilter) -> [SwatchRecord] {
        switch filter {
        case .all:
            return allColors.sorted { $0.createdAt > $1.createdAt }
        case .recent:
            return recentColors
        case .palette(let id):
            return palette(id: id)?.sortedColors ?? []
        }
    }

    func paletteContaining(swatchID: UUID) -> PaletteRecord? {
        palettes.first { palette in palette.colors.contains { $0.id == swatchID } }
    }

    func load() {
        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: libraryFileURL.path) {
                let data = try Data(contentsOf: libraryFileURL)
                var loaded = try decoder.decode(LibraryDocument.self, from: data)
                if loaded.palettes.isEmpty {
                    loaded.palettes = [PaletteRecord(name: L10n.string("default_palette"), sortOrder: 0)]
                }
                document = loaded
            } else {
                document = .empty(defaultPaletteName: L10n.string("default_palette"))
                try writeNow()
            }
            migrateLegacyNames()
            didLoad = true
            lastError = nil
        } catch {
            lastError = error.localizedDescription
            document = .empty(defaultPaletteName: L10n.string("default_palette"))
            didLoad = true
        }
    }

    func reloadFromDisk() {
        load()
    }

    func revealInFinder() {
        try? FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([libraryFileURL])
    }

    func palette(id: UUID?) -> PaletteRecord? {
        guard let id else { return palettes.first }
        return document.palettes.first { $0.id == id }
    }

    func createPalette(named name: String) -> PaletteRecord {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let palette = PaletteRecord(
            name: trimmed.isEmpty ? L10n.string("default_palette") : trimmed,
            sortOrder: (document.palettes.map(\.sortOrder).max() ?? -1) + 1
        )
        document.palettes.append(palette)
        scheduleSave()
        return palette
    }

    func deletePalette(id: UUID) {
        document.palettes.removeAll { $0.id == id }
        if document.palettes.isEmpty {
            document.palettes = [PaletteRecord(name: L10n.string("default_palette"), sortOrder: 0)]
        }
        scheduleSave()
    }

    func renamePalette(id: UUID, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = document.palettes.firstIndex(where: { $0.id == id }) else { return }
        document.palettes[index].name = trimmed
        scheduleSave()
    }

    @discardableResult
    func addSwatch(
        red: Double,
        green: Double,
        blue: Double,
        alpha: Double,
        hex: String,
        toPaletteID: UUID?,
        name: String? = nil,
        notes: String? = nil,
        source: String = "eyedropper"
    ) -> SwatchRecord {
        let targetID = toPaletteID ?? document.palettes.sorted { $0.sortOrder < $1.sortOrder }.first?.id
        guard let targetID,
              let index = document.palettes.firstIndex(where: { $0.id == targetID }) else {
            let palette = createPalette(named: L10n.string("default_palette"))
            return addSwatch(
                red: red,
                green: green,
                blue: blue,
                alpha: alpha,
                hex: hex,
                toPaletteID: palette.id,
                name: name,
                notes: notes,
                source: source
            )
        }

        let nextOrder = (document.palettes[index].colors.map(\.sortOrder).max() ?? -1) + 1
        let swatch = SwatchRecord(
            red: red,
            green: green,
            blue: blue,
            alpha: alpha,
            hex: hex,
            name: name,
            notes: notes,
            source: source,
            sortOrder: nextOrder
        )
        document.palettes[index].colors.append(swatch)
        document.palettes[index].updatedAt = .now
        document.lastSampledID = swatch.id
        scheduleSave()
        return swatch
    }

    @discardableResult
    func createPalette(from draft: AssociationPaletteDraft, source: String = "association") -> PaletteRecord {
        let palette = createPalette(named: draft.name)
        addColors(from: draft, toPaletteID: palette.id, source: source)
        return self.palette(id: palette.id) ?? palette
    }

    func addColors(
        from draft: AssociationPaletteDraft,
        toPaletteID: UUID,
        source: String = "image"
    ) {
        for color in draft.colors {
            addSwatch(
                red: color.red,
                green: color.green,
                blue: color.blue,
                alpha: 1,
                hex: color.hex,
                toPaletteID: toPaletteID,
                name: color.name,
                notes: draft.association,
                source: source
            )
        }
    }

    func updateNotes(swatchID: UUID, notes: String) {
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        for pIndex in document.palettes.indices {
            if let cIndex = document.palettes[pIndex].colors.firstIndex(where: { $0.id == swatchID }) {
                document.palettes[pIndex].colors[cIndex].notes = trimmed.isEmpty ? nil : trimmed
                document.palettes[pIndex].updatedAt = .now
                scheduleSave()
                return
            }
        }
    }

    func deleteSwatch(id: UUID) {
        for pIndex in document.palettes.indices {
            document.palettes[pIndex].colors.removeAll { $0.id == id }
        }
        if document.lastSampledID == id {
            document.lastSampledID = lastSampled?.id
        }
        scheduleSave()
    }

    func moveSwatches(in paletteID: UUID, from source: IndexSet, to destination: Int) {
        guard let pIndex = document.palettes.firstIndex(where: { $0.id == paletteID }) else { return }
        var ordered = document.palettes[pIndex].sortedColors
        ordered.move(fromOffsets: source, toOffset: destination)
        for index in ordered.indices {
            ordered[index].sortOrder = index
        }
        document.palettes[pIndex].colors = ordered
        scheduleSave()
    }

    func renameSwatch(id: UUID, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        for pIndex in document.palettes.indices {
            if let cIndex = document.palettes[pIndex].colors.firstIndex(where: { $0.id == id }) {
                document.palettes[pIndex].colors[cIndex].name = trimmed.isEmpty ? nil : trimmed
                scheduleSave()
                return
            }
        }
    }

    private func migrateLegacyNames() {
        let legacy: Set<String> = ["Untitled", "Без названия", "default_palette"]
        let proper = L10n.string("default_palette")
        var changed = false
        for index in document.palettes.indices where legacy.contains(document.palettes[index].name) {
            document.palettes[index].name = proper
            changed = true
        }
        if changed { scheduleSave() }
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            try? writeNow()
        }
    }

    private func writeNow() throws {
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        let data = try encoder.encode(document)
        try data.write(to: libraryFileURL, options: [.atomic])
        lastError = nil
    }
}
