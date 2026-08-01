import SwiftUI

struct AssociationPaletteSheet: View {
    @Bindable var appState: AppState
    @Environment(\.appLanguage) private var language
    @Environment(\.dismiss) private var dismiss

    @AppStorage(AppStorageKey.localLLMModelPath) private var modelPath = ""

    @State private var prompt = ""
    @State private var draft: AssociationPaletteDraft?
    @State private var isWorking = false
    @State private var statusText = ""
    @State private var errorText: String?

    private var model: LocalMLXModel? {
        guard !modelPath.isEmpty else { return nil }
        return LocalMLXModelScanner.inspect(URL(fileURLWithPath: modelPath))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            content
            Divider()
            footer
        }
        .frame(width: 520, height: 560)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L10n.t("association_title", language: language))
                .font(.title2.weight(.semibold))
            Text(L10n.t("association_subtitle", language: language))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                modelRow

                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.t("association_prompt_label", language: language))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField(
                        L10n.t("association_prompt_placeholder", language: language),
                        text: $prompt,
                        axis: .vertical
                    )
                    .textFieldStyle(.plain)
                    .lineLimit(2...4)
                    .padding(12)
                    .background(Color.primary.opacity(0.05))
                    .clipShape(.rect(cornerRadius: PilettoTheme.radius, style: .continuous))
                    .disabled(isWorking)
                }

                if let errorText {
                    Text(errorText)
                        .font(.caption)
                        .foregroundStyle(.red)
                } else if isWorking {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text(statusText.isEmpty ? L10n.t("association_generating", language: language) : statusText)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }

                if let draft {
                    preview(draft)
                }
            }
            .padding(20)
        }
    }

    private var modelRow: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "externaldrive")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.t("llm_model", language: language))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                if let model, model.isRunnable {
                    Text(model.displayName)
                        .font(.body.weight(.medium))
                    Text(model.directory.path)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                } else if modelPath.isEmpty {
                    Text(L10n.t("llm_model_none", language: language))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    Text(L10n.t("llm_error_invalid_model", language: language))
                        .font(.callout)
                        .foregroundStyle(.red)
                }
            }

            Spacer(minLength: 8)

            Button(L10n.t(modelPath.isEmpty ? "llm_choose" : "llm_change", language: language)) {
                if let url = LocalMLXModelScanner.chooseModelDirectory() {
                    modelPath = url.path
                    errorText = nil
                    draft = nil
                }
            }
            .disabled(isWorking)
        }
        .padding(12)
        .background(Color.primary.opacity(0.04))
        .clipShape(.rect(cornerRadius: PilettoTheme.radius, style: .continuous))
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
                        Text(color.name)
                            .font(.caption2.weight(.medium))
                            .lineLimit(1)
                        Text(color.hex)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var footer: some View {
        HStack {
            Button(L10n.t("cancel", language: language)) {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
            .disabled(isWorking)

            Spacer()

            if draft != nil {
                Button(L10n.t("association_again", language: language)) {
                    Task { await generate() }
                }
                .disabled(isWorking || !canGenerate)

                Button(L10n.t("association_save", language: language)) {
                    saveDraft()
                }
                .buttonStyle(.borderedProminent)
                .disabled(isWorking)
                .keyboardShortcut(.defaultAction)
            } else {
                Button(L10n.t("association_generate", language: language)) {
                    Task { await generate() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isWorking || !canGenerate)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
    }

    private var canGenerate: Bool {
        guard let model, model.isRunnable else { return false }
        return !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func generate() async {
        errorText = nil
        draft = nil
        guard let model, model.isRunnable else {
            errorText = L10n.t("llm_error_no_model", language: language)
            return
        }

        isWorking = true
        statusText = L10n.t("association_loading_model", language: language)
        defer {
            isWorking = false
            statusText = ""
        }

        do {
            statusText = L10n.t("association_generating", language: language)
            let result = try await LocalLLMService.shared.generatePalette(
                association: prompt,
                modelDirectory: model.directory
            )
            draft = result
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func saveDraft() {
        guard let draft else { return }
        let palette = appState.library.createPalette(from: draft)
        appState.filter = .palette(palette.id)
        appState.selectedColorID = palette.sortedColors.first?.id
        dismiss()
    }
}
