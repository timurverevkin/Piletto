import AppKit
import SwiftUI

private enum ImagePaletteDestination: Equatable {
    case newPalette
    case existing(UUID)
}

struct ImagePaletteSheet: View {
    @Bindable var appState: AppState
    @Environment(\.appLanguage) private var language
    @Environment(\.dismiss) private var dismiss

    @State private var draft: AssociationPaletteDraft?
    @State private var isWorking = false
    @State private var errorText: String?
    @State private var extractTask: Task<Void, Never>?
    @State private var destination: ImagePaletteDestination = .newPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            content
            Divider()
            footer
        }
        .frame(width: 520, height: 580)
        .onAppear {
            seedDestination()
            startExtract()
        }
        .onDisappear {
            extractTask?.cancel()
            extractTask = nil
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L10n.t("image_palette_title", language: language))
                .font(.title2.weight(.semibold))
            Text(L10n.t("image_palette_subtitle", language: language))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let image = appState.pendingImageForPalette {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 140)
                        .frame(maxWidth: .infinity)
                        .clipShape(.rect(cornerRadius: PilettoTheme.radius, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: PilettoTheme.radius, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                        }
                }

                if let errorText {
                    Text(errorText)
                        .font(.caption)
                        .foregroundStyle(.red)
                } else if isWorking {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text(L10n.t("image_palette_extracting", language: language))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }

                if let draft {
                    preview(draft)
                    destinationPicker
                }
            }
            .padding(20)
        }
    }

    private func preview(_ draft: AssociationPaletteDraft) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(draft.name)
                .font(.headline)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 72), spacing: 10)],
                spacing: 10
            ) {
                ForEach(draft.colors) { color in
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color(.sRGB, red: color.red, green: color.green, blue: color.blue, opacity: 1))
                            .frame(height: 56)
                            .overlay {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                            }
                        Text(color.hex)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var destinationPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t("image_palette_destination", language: language))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            VStack(spacing: 0) {
                destinationRow(
                    title: L10n.t("image_palette_new", language: language),
                    subtitle: L10n.t("image_palette_new_help", language: language),
                    selected: {
                        if case .newPalette = destination { return true }
                        return false
                    }()
                ) {
                    destination = .newPalette
                }

                if !appState.library.palettes.isEmpty {
                    Divider().padding(.leading, 36)

                    ForEach(appState.library.palettes) { palette in
                        destinationRow(
                            title: String(
                                format: L10n.t("image_palette_add_to", language: language),
                                palette.name
                            ),
                            subtitle: String(
                                format: L10n.t("image_palette_add_to_count", language: language),
                                palette.colors.count
                            ),
                            selected: {
                                if case .existing(let id) = destination { return id == palette.id }
                                return false
                            }()
                        ) {
                            destination = .existing(palette.id)
                        }

                        if palette.id != appState.library.palettes.last?.id {
                            Divider().padding(.leading, 36)
                        }
                    }
                }
            }
            .background(Color.primary.opacity(0.04))
            .clipShape(.rect(cornerRadius: PilettoTheme.radius, style: .continuous))
        }
    }

    private func destinationRow(
        title: String,
        subtitle: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                    .frame(width: 20, height: 20)
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var footer: some View {
        HStack {
            Button(L10n.t("cancel", language: language)) {
                extractTask?.cancel()
                appState.pendingImageForPalette = nil
                appState.pendingImageName = nil
                dismiss()
            }
            .keyboardShortcut(.cancelAction)

            Spacer()

            Button(primaryActionTitle) {
                saveDraft()
            }
            .buttonStyle(.borderedProminent)
            .disabled(draft == nil || isWorking || !destinationIsValid)
            .keyboardShortcut(.defaultAction)
        }
        .padding(16)
    }

    private var primaryActionTitle: String {
        switch destination {
        case .newPalette:
            L10n.t("image_palette_save", language: language)
        case .existing:
            L10n.t("image_palette_add", language: language)
        }
    }

    private var destinationIsValid: Bool {
        switch destination {
        case .newPalette:
            true
        case .existing(let id):
            appState.library.palette(id: id) != nil
        }
    }

    private func seedDestination() {
        if case .palette(let id) = appState.filter,
           appState.library.palette(id: id) != nil {
            destination = .existing(id)
        } else if let first = appState.library.palettes.first {
            destination = .existing(first.id)
        } else {
            destination = .newPalette
        }
    }

    private func startExtract() {
        guard let image = appState.pendingImageForPalette else {
            errorText = L10n.t("image_palette_error_unreadable", language: language)
            return
        }

        extractTask?.cancel()
        draft = nil
        errorText = nil
        isWorking = true

        let suggestedName = appState.pendingImageName ?? "Image"
        extractTask = Task {
            do {
                let result = try await ImagePaletteService.extractPalette(
                    from: image,
                    suggestedName: suggestedName
                )
                guard !Task.isCancelled else { return }
                draft = result
                isWorking = false
            } catch is CancellationError {
                // Sheet dismissed or replaced.
            } catch {
                guard !Task.isCancelled else { return }
                errorText = error.localizedDescription
                isWorking = false
            }
        }
    }

    private func saveDraft() {
        guard let draft else { return }

        switch destination {
        case .newPalette:
            let palette = appState.library.createPalette(from: draft, source: "image")
            appState.filter = .palette(palette.id)
            appState.selectedColorID = palette.sortedColors.first?.id

        case .existing(let id):
            appState.library.addColors(from: draft, toPaletteID: id, source: "image")
            appState.filter = .palette(id)
            if let palette = appState.library.palette(id: id) {
                appState.selectedColorID = palette.sortedColors.last?.id
            }
        }

        appState.pendingImageForPalette = nil
        appState.pendingImageName = nil
        dismiss()
    }
}
