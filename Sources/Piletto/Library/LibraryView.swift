import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @Bindable var appState: AppState
    @Environment(\.appLanguage) private var language
    @Environment(\.openSettings) private var openSettings
    @FocusState private var searchFocused: Bool
    @State private var palettePendingDelete: PaletteRecord?
    @State private var renameText = ""
    @State private var colorToRename: SwatchRecord?
    @State private var renamePaletteText = ""
    @State private var paletteToRename: PaletteRecord?
    @State private var colorPendingDelete: SwatchRecord?
    @State private var isDropTargeted = false

    private var colors: [SwatchRecord] { appState.visibleColors }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 220)

            centerColumn
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            LibraryInspectorView(
                appState: appState,
                onDeleteSwatch: { colorPendingDelete = $0 }
            )
            .frame(width: 292)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    Task { await appState.sampleAndStore() }
                } label: {
                    Label(L10n.t("sample", language: language), systemImage: "eyedropper.halffull")
                }
                .disabled(appState.isSampling)
                .help(L10n.t("sample", language: language))

                Button {
                    appState.openColorPanel()
                } label: {
                    Label(L10n.t("color_panel", language: language), systemImage: "paintpalette")
                }
                .help(L10n.t("color_panel", language: language))

                Button {
                    appState.showAssociationSheet = true
                } label: {
                    Label(L10n.t("association_title", language: language), systemImage: "text.bubble")
                }
                .help(L10n.t("association_title", language: language))

                Button {
                    openSettings()
                } label: {
                    Label(L10n.t("settings", language: language), systemImage: "gearshape")
                }
                .help(L10n.t("settings", language: language))

                Button {
                    appState.library.reloadFromDisk()
                } label: {
                    Label(L10n.t("reload", language: language), systemImage: "arrow.clockwise")
                }
                .help(L10n.t("reload", language: language))

                Button {
                    appState.library.revealInFinder()
                } label: {
                    Label(L10n.t("show_in_finder", language: language), systemImage: "folder")
                }
                .help(L10n.t("show_in_finder", language: language))
            }
        }
        .sheet(isPresented: $appState.showAssociationSheet) {
            AssociationPaletteSheet(appState: appState)
        }
        .sheet(isPresented: $appState.showImagePaletteSheet, onDismiss: {
            appState.pendingImageForPalette = nil
            appState.pendingImageName = nil
        }) {
            ImagePaletteSheet(appState: appState)
        }
        .onPasteCommand(of: Self.pasteTypes) { providers in
            handlePaste(providers)
        }
        .alert(L10n.t("new_palette", language: language), isPresented: $appState.showNewPaletteAlert) {
            TextField(L10n.t("palette_name", language: language), text: $appState.newPaletteName)
            Button(L10n.t("create", language: language)) {
                appState.createPalette(named: appState.newPaletteName)
            }
            Button(L10n.t("cancel", language: language), role: .cancel) {}
        }
        .alert(L10n.t("rename", language: language), isPresented: Binding(
            get: { colorToRename != nil },
            set: { if !$0 { colorToRename = nil } }
        )) {
            TextField(L10n.t("swatch_name", language: language), text: $renameText)
            Button(L10n.t("save", language: language)) {
                if let colorToRename { appState.renameColor(colorToRename, to: renameText) }
                colorToRename = nil
            }
            Button(L10n.t("cancel", language: language), role: .cancel) { colorToRename = nil }
        }
        .alert(L10n.t("rename", language: language), isPresented: Binding(
            get: { paletteToRename != nil },
            set: { if !$0 { paletteToRename = nil } }
        )) {
            TextField(L10n.t("palette_name", language: language), text: $renamePaletteText)
            Button(L10n.t("save", language: language)) {
                if let paletteToRename {
                    appState.library.renamePalette(id: paletteToRename.id, to: renamePaletteText)
                }
                paletteToRename = nil
            }
            Button(L10n.t("cancel", language: language), role: .cancel) { paletteToRename = nil }
        }
        .confirmationDialog(
            deleteTitle,
            isPresented: Binding(
                get: { palettePendingDelete != nil },
                set: { if !$0 { palettePendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(L10n.t("delete_palette", language: language), role: .destructive) {
                if let palettePendingDelete { appState.deletePalette(palettePendingDelete) }
                palettePendingDelete = nil
            }
            Button(L10n.t("keep_palette", language: language), role: .cancel) {
                palettePendingDelete = nil
            }
        } message: {
            if let palettePendingDelete {
                Text(String(format: L10n.t("delete_palette_body", language: language), palettePendingDelete.colors.count))
            }
        }
        .confirmationDialog(
            deleteSwatchTitle,
            isPresented: Binding(
                get: { colorPendingDelete != nil },
                set: { if !$0 { colorPendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(L10n.t("delete_swatch", language: language), role: .destructive) {
                if let colorPendingDelete { appState.deleteColor(colorPendingDelete) }
                colorPendingDelete = nil
            }
            Button(L10n.t("keep_swatch", language: language), role: .cancel) {
                colorPendingDelete = nil
            }
        }
        .onAppear {
            if case .all = appState.filter, let first = appState.library.palettes.first {
                appState.filter = .palette(first.id)
            }
        }
    }

    private var deleteTitle: String {
        guard let palette = palettePendingDelete else { return "" }
        return String(format: L10n.t("delete_palette_title", language: language), palette.name)
    }

    private var deleteSwatchTitle: String {
        guard let color = colorPendingDelete else { return "" }
        return String(format: L10n.t("delete_swatch_title", language: language), color.displayName)
    }

    // MARK: - Sidebar (custom — no List separators)

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                sectionLabel(L10n.t("library", language: language))
                navRow(
                    title: L10n.t("all_colors", language: language),
                    systemImage: "square.grid.2x2",
                    count: appState.library.totalColorCount,
                    filter: .all
                )
                navRow(
                    title: L10n.t("recent", language: language),
                    systemImage: "clock",
                    count: appState.library.recentColors.count,
                    filter: .recent
                )
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    sectionLabel(L10n.t("palettes", language: language))
                    Spacer()
                    Menu {
                        Button(L10n.t("new_palette", language: language)) {
                            appState.newPaletteName = ""
                            appState.showNewPaletteAlert = true
                        }
                        Button(L10n.t("image_palette_choose", language: language)) {
                            appState.chooseImageForPalette()
                        }
                        Button(L10n.t("association_title", language: language)) {
                            appState.showAssociationSheet = true
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                            .background(Color.primary.opacity(0.06))
                            .clipShape(.circle)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .help(L10n.t("new_palette", language: language))
                    .accessibilityLabel(L10n.t("new_palette", language: language))
                }

                ForEach(appState.library.palettes) { palette in
                    paletteRow(palette)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.bottom, 2)
    }

    private func navRow(title: String, systemImage: String, count: Int, filter: LibraryFilter) -> some View {
        let selected = appState.filter == filter
        return Button {
            appState.filter = filter
            appState.selectedColorID = nil
        } label: {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                    .frame(width: 18)

                Text(title)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: 0)

                Text("\(count)")
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(selected ? Color.accentColor.opacity(0.16) : Color.clear)
            .clipShape(.rect(cornerRadius: PilettoTheme.radius, style: .continuous))
            .contentShape(.rect(cornerRadius: PilettoTheme.radius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func paletteRow(_ palette: PaletteRecord) -> some View {
        let filter = LibraryFilter.palette(palette.id)
        let selected = appState.filter == filter
        return Button {
            appState.filter = filter
            appState.selectedColorID = nil
        } label: {
            HStack(spacing: 10) {
                Circle()
                    .fill(paletteDot(palette))
                    .frame(width: 10, height: 10)
                    .overlay {
                        Circle().strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                    }
                    .frame(width: 18)

                Text(palette.name)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: 0)

                Text("\(palette.colors.count)")
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(selected ? Color.accentColor.opacity(0.16) : Color.clear)
            .clipShape(.rect(cornerRadius: PilettoTheme.radius, style: .continuous))
            .contentShape(.rect(cornerRadius: PilettoTheme.radius, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(L10n.t("image_palette_add_from", language: language)) {
                appState.filter = .palette(palette.id)
                appState.chooseImageForPalette()
            }
            Button(L10n.t("rename", language: language)) {
                renamePaletteText = palette.name
                paletteToRename = palette
            }
            Button(L10n.t("delete", language: language), role: .destructive) {
                palettePendingDelete = palette
            }
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func paletteDot(_ palette: PaletteRecord) -> Color {
        if let accent = palette.accentColor {
            return Color(.sRGB, red: accent.r, green: accent.g, blue: accent.b, opacity: 1)
        }
        return Color.secondary.opacity(0.3)
    }

    // MARK: - Center

    private var centerColumn: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 12)

            imageImportStrip
                .padding(.horizontal, 20)
                .padding(.bottom, 14)

            if colors.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 132, maximum: 176), spacing: 14)],
                        spacing: 14
                    ) {
                        ForEach(colors) { item in
                            SwatchCardView(
                                item: item,
                                isSelected: appState.selectedColorID == item.id,
                                onSelect: { appState.selectedColorID = item.id },
                                onRename: {
                                    renameText = item.name ?? ""
                                    colorToRename = item
                                },
                                onDelete: { colorPendingDelete = item }
                            )
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay {
            if isDropTargeted {
                dropTargetOverlay
            }
        }
        .onDrop(
            of: Self.dropTypes,
            isTargeted: $isDropTargeted,
            perform: handleDrop
        )
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Color.primary.opacity(0.06))
                .frame(width: 1)
        }
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.primary.opacity(0.06))
                .frame(width: 1)
        }
    }

    private var imageImportStrip: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.t("image_palette_strip_title", language: language))
                    .font(.subheadline.weight(.semibold))
                Text(L10n.t("image_palette_strip_body", language: language))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button(L10n.t("image_palette_choose_short", language: language)) {
                appState.chooseImageForPalette()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color.primary.opacity(0.04))
        .clipShape(.rect(cornerRadius: PilettoTheme.radius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: PilettoTheme.radius, style: .continuous)
                .strokeBorder(
                    isDropTargeted ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.06),
                    style: StrokeStyle(lineWidth: isDropTargeted ? 1.5 : 1, dash: isDropTargeted ? [] : [5, 4])
                )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.t("image_palette_strip_title", language: language))
        .accessibilityHint(L10n.t("image_palette_strip_body", language: language))
    }

    private var dropTargetOverlay: some View {
        RoundedRectangle(cornerRadius: PilettoTheme.radius, style: .continuous)
            .fill(Color.accentColor.opacity(0.08))
            .overlay {
                RoundedRectangle(cornerRadius: PilettoTheme.radius, style: .continuous)
                    .strokeBorder(Color.accentColor, lineWidth: 2)
            }
            .overlay {
                VStack(spacing: 10) {
                    Image(systemName: "photo.badge.plus")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                    Text(L10n.t("image_palette_drop_hint", language: language))
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                .padding(24)
                .background(.regularMaterial, in: .rect(cornerRadius: 14, style: .continuous))
            }
            .padding(8)
            .allowsHitTesting(false)
    }

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(appState.titleForFilter)
                        .font(.title2.weight(.semibold))
                        .tracking(-0.3)

                    Text("\(colors.count)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.primary.opacity(0.06))
                        .clipShape(.capsule)
                }

                if case .palette = appState.filter, let palette = appState.selectedPalette {
                    Text("\(L10n.t("working_palette", language: language)) · \(relativeUpdate(palette.updatedAt))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                TextField(L10n.t("search_colors", language: language), text: $appState.searchText)
                    .textFieldStyle(.plain)
                    .focused($searchFocused)
                    .frame(minWidth: 140, idealWidth: 180)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(.quaternary.opacity(0.5))
            .clipShape(.capsule)
            .overlay {
                KeyboardShortcutCatcher(isFocused: $searchFocused)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            VStack(spacing: 14) {
                Image(systemName: "paintpalette")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .symbolRenderingMode(.monochrome)

                Text(L10n.t("empty_swatches_title", language: language))
                    .font(.title3.weight(.semibold))

                Text(L10n.t("empty_swatches_body", language: language))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                HStack(spacing: 10) {
                    Button {
                        Task { await appState.sampleAndStore() }
                    } label: {
                        Label(L10n.t("sample", language: language), systemImage: "eyedropper.halffull")
                            .padding(.horizontal, 4)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .clipShape(.capsule)

                    Button {
                        appState.openColorPanel()
                    } label: {
                        Label(L10n.t("color_panel", language: language), systemImage: "paintpalette")
                            .padding(.horizontal, 4)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .clipShape(.capsule)
                }
            }

            Text(L10n.t("drag_to_add", language: language))
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }

    private static let pasteboardImageTypes: [UTType] = [
        .image, .png, .jpeg, .tiff, .gif, .webP, .heic, .bmp
    ]

    private static let pasteTypes: [UTType] = {
        var types = pasteboardImageTypes
        if let color = UTType(NSPasteboard.PasteboardType.color.rawValue) {
            types.append(color)
        }
        return types
    }()

    private static let dropTypes: [UTType] = {
        var types: [UTType] = [.image, .png, .jpeg, .tiff, .gif, .webP, .heic, .bmp, .fileURL]
        if let color = UTType(NSPasteboard.PasteboardType.color.rawValue) {
            types.insert(color, at: 0)
        }
        return types
    }()

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        if handleColorProvider(providers) { return true }

        if let provider = providers.first(where: isImageProvider) {
            return loadDroppedImage(from: provider)
        }

        return false
    }

    private func handlePaste(_ providers: [NSItemProvider]) {
        if handleColorProvider(providers) { return }

        if let provider = providers.first(where: isImageProvider),
           loadDroppedImage(
            from: provider,
            fallbackName: L10n.t("image_palette_clipboard_name", language: language)
           ) {
            return
        }

        _ = appState.pasteFromClipboard()
    }

    @discardableResult
    private func handleColorProvider(_ providers: [NSItemProvider]) -> Bool {
        let colorType = NSPasteboard.PasteboardType.color.rawValue
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(colorType) })
        else { return false }

        provider.loadDataRepresentation(forTypeIdentifier: colorType) { data, _ in
            guard let data,
                  let color = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: data)
            else { return }
            Task { @MainActor in
                appState.storeColor(from: color, source: "drop")
            }
        }
        return true
    }

    private func isImageProvider(_ provider: NSItemProvider) -> Bool {
        if provider.canLoadObject(ofClass: NSImage.self) { return true }
        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) { return true }
        return Self.pasteboardImageTypes.contains { provider.hasItemConformingToTypeIdentifier($0.identifier) }
    }

    @discardableResult
    private func loadDroppedImage(
        from provider: NSItemProvider,
        fallbackName: String? = nil
    ) -> Bool {
        if provider.canLoadObject(ofClass: NSImage.self) {
            provider.loadObject(ofClass: NSImage.self) { object, _ in
                guard let image = object as? NSImage, image.isValid else { return }
                Task { @MainActor in
                    appState.openImagePalette(from: image, name: fallbackName)
                }
            }
            return true
        }

        for type in Self.pasteboardImageTypes where provider.hasItemConformingToTypeIdentifier(type.identifier) {
            provider.loadDataRepresentation(forTypeIdentifier: type.identifier) { data, _ in
                guard let data, let image = NSImage(data: data), image.isValid else { return }
                Task { @MainActor in
                    appState.openImagePalette(from: image, name: fallbackName)
                }
            }
            return true
        }

        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let url: URL? = {
                    if let url = item as? URL { return url }
                    if let data = item as? Data {
                        return URL(dataRepresentation: data, relativeTo: nil)
                    }
                    return nil
                }()
                guard let url else { return }
                let type = UTType(filenameExtension: url.pathExtension)
                guard type?.conforms(to: .image) == true,
                      let image = NSImage(contentsOf: url),
                      image.isValid else { return }
                let name = url.deletingPathExtension().lastPathComponent
                Task { @MainActor in
                    appState.openImagePalette(from: image, name: name)
                }
            }
            return true
        }

        return false
    }

    private func relativeUpdate(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) {
            return String(format: L10n.t("today_at", language: language), date.formatted(date: .omitted, time: .shortened))
        }
        return date.formatted(date: .abbreviated, time: .omitted)
    }
}

private struct KeyboardShortcutCatcher: View {
    @FocusState.Binding var isFocused: Bool

    var body: some View {
        Button("") { isFocused = true }
            .keyboardShortcut("f", modifiers: .command)
            .opacity(0)
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
    }
}
