import AppKit
import Foundation
import Observation
import SwiftUI

@Observable
@MainActor
final class AppState {
    var library = LibraryStore()
    var isSampling = false
    var lastCopiedFormat: ColorFormat?
    var lastCopiedValue: String?
    var copiedFlashToken = UUID()
    var filter: LibraryFilter = .all
    var selectedColorID: UUID?
    var searchText = ""
    var showNewPaletteAlert = false
    var newPaletteName = ""
    var showAssociationSheet = false
    var showImagePaletteSheet = false
    var pendingImageForPalette: NSImage?
    var pendingImageName: String?
    var languageChooserNeeded: Bool

    private var copyClearTask: Task<Void, Never>?

    init() {
        languageChooserNeeded = !UserDefaults.standard.bool(forKey: AppStorageKey.hasChosenLanguage)
    }

    func bootstrap() {
        library.load()
        if case .palette = filter { return }
        if let first = library.palettes.first {
            filter = .palette(first.id)
        } else {
            filter = .all
        }
    }

    var selectedPaletteID: UUID? {
        if case .palette(let id) = filter { return id }
        return library.palettes.first?.id
    }

    var selectedPalette: PaletteRecord? {
        library.palette(id: selectedPaletteID)
    }

    var visibleColors: [SwatchRecord] {
        let base = library.colors(for: filter)
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return base }
        return base.filter {
            $0.hex.localizedCaseInsensitiveContains(query)
                || ($0.name?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    var selectedSwatch: SwatchRecord? {
        if let id = selectedColorID,
           let match = library.allColors.first(where: { $0.id == id }) {
            return match
        }
        return visibleColors.first ?? library.lastSampled
    }

    var titleForFilter: String {
        switch filter {
        case .all: L10n.t("all_colors")
        case .recent: L10n.t("recent")
        case .palette(let id): library.palette(id: id)?.name ?? L10n.t("swatches")
        }
    }

    func sampleAndStore() async {
        guard !isSampling else { return }
        isSampling = true
        defer { isSampling = false }

        guard let nsColor = await ColorSamplerService.sample() else { return }
        storeColor(from: nsColor, source: "eyedropper")
    }

    func openColorPanel() {
        let initial = selectedSwatch.map {
            NSColor(srgbRed: $0.red, green: $0.green, blue: $0.blue, alpha: $0.alpha)
        }
        ColorPanelService.shared.present(
            addTitle: L10n.t("add_color"),
            initialColor: initial
        ) { [weak self] color in
            self?.storeColor(from: color, source: "colorPanel")
        }
    }

    @discardableResult
    func storeColor(from nsColor: NSColor, source: String) -> SwatchRecord {
        let comps = ColorConversion.components(from: nsColor)
        let format = ColorFormat(rawValue: UserDefaults.standard.string(forKey: AppStorageKey.defaultCopyFormat) ?? "") ?? .hex
        let value = ColorConversion.string(
            red: comps.r,
            green: comps.g,
            blue: comps.b,
            alpha: comps.a,
            format: format
        )
        ClipboardService.copy(value)
        flashCopied(format, value: value)

        let targetPalette: UUID? = {
            if case .palette(let id) = filter { return id }
            return library.palettes.first?.id
        }()

        let swatch = library.addSwatch(
            red: comps.r,
            green: comps.g,
            blue: comps.b,
            alpha: comps.a,
            hex: comps.hex,
            toPaletteID: targetPalette,
            source: source
        )
        selectedColorID = swatch.id
        if case .palette = filter {
            // stay on current palette
        } else if let targetPalette {
            filter = .palette(targetPalette)
        }

        NSApp.activate(ignoringOtherApps: true)
        return swatch
    }

    func copy(_ item: SwatchRecord, format: ColorFormat) {
        let value = ColorConversion.string(for: item, format: format)
        ClipboardService.copy(value)
        flashCopied(format, value: value)
    }

    func flashCopied(_ format: ColorFormat, value: String) {
        lastCopiedFormat = format
        lastCopiedValue = value
        copiedFlashToken = UUID()
        let token = copiedFlashToken
        copyClearTask?.cancel()
        copyClearTask = Task {
            try? await Task.sleep(for: .milliseconds(1600))
            guard !Task.isCancelled, copiedFlashToken == token else { return }
            lastCopiedFormat = nil
            lastCopiedValue = nil
        }
    }

    func createPalette(named name: String) {
        let palette = library.createPalette(named: name)
        filter = .palette(palette.id)
        selectedColorID = nil
    }

    func deletePalette(_ palette: PaletteRecord) {
        library.deletePalette(id: palette.id)
        filter = library.palettes.first.map { .palette($0.id) } ?? .all
        selectedColorID = nil
    }

    func deleteColor(_ item: SwatchRecord) {
        if selectedColorID == item.id {
            selectedColorID = nil
        }
        library.deleteSwatch(id: item.id)
    }

    func renameColor(_ item: SwatchRecord, to name: String) {
        library.renameSwatch(id: item.id, to: name)
    }

    func moveColors(from source: IndexSet, to destination: Int, in palette: PaletteRecord) {
        library.moveSwatches(in: palette.id, from: source, to: destination)
    }

    func openImagePalette(from image: NSImage, name: String?) {
        pendingImageForPalette = image
        pendingImageName = name
        showImagePaletteSheet = true
        NSApp.activate(ignoringOtherApps: true)
    }

    func chooseImageForPalette() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image]
        panel.message = L10n.t("image_palette_choose_message")

        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let image = NSImage(contentsOf: url) else { return }
        openImagePalette(from: image, name: url.deletingPathExtension().lastPathComponent)
    }

    /// Paste image → palette sheet; paste color → add swatch. Returns whether anything was handled.
    @discardableResult
    func pasteFromClipboard() -> Bool {
        if let image = ClipboardService.readImage() {
            openImagePalette(from: image, name: L10n.t("image_palette_clipboard_name"))
            return true
        }
        if let color = ClipboardService.readColor() {
            storeColor(from: color, source: "drop")
            return true
        }
        return false
    }
}

enum AppStorageKey {
    static let appLanguage = "appLanguage"
    static let defaultCopyFormat = "defaultCopyFormat"
    static let hasChosenLanguage = "hasChosenLanguage"
    static let cmykICCProfilePath = "cmykICCProfilePath"
    static let localLLMModelPath = "localLLMModelPath"
    static let hideFromDock = "hideFromDock"
}

enum PilettoWindowID {
    static let library = "library"
}
