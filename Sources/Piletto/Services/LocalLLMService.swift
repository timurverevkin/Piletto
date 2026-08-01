import Foundation
import MLXHuggingFace
import MLXLLM
import MLXLMCommon
import MLXVLM
import Tokenizers

struct AssociationColorDraft: Identifiable, Equatable, Sendable {
    var id = UUID()
    var name: String
    var hex: String
    var red: Double
    var green: Double
    var blue: Double
}

struct AssociationPaletteDraft: Equatable, Sendable {
    var name: String
    var colors: [AssociationColorDraft]
    var association: String
}

enum LocalLLMError: LocalizedError {
    case noModelSelected
    case invalidModelFolder
    case emptyPrompt
    case loadFailed(String)
    case generationFailed(String)
    case invalidPaletteOutput

    var errorDescription: String? {
        switch self {
        case .noModelSelected:
            L10n.t("llm_error_no_model")
        case .invalidModelFolder:
            L10n.t("llm_error_invalid_model")
        case .emptyPrompt:
            L10n.t("llm_error_empty_prompt")
        case .loadFailed(let message):
            String(format: L10n.t("llm_error_load"), message)
        case .generationFailed(let message):
            String(format: L10n.t("llm_error_generate"), message)
        case .invalidPaletteOutput:
            L10n.t("llm_error_bad_output")
        }
    }
}

/// Native MLX inference against a user-selected local model folder.
actor LocalLLMService {
    static let shared = LocalLLMService()

    private var container: ModelContainer?
    private var loadedSourcePath: String?

    func unload() {
        container = nil
        loadedSourcePath = nil
    }

    func generatePalette(
        association: String,
        modelDirectory: URL
    ) async throws -> AssociationPaletteDraft {
        let prompt = association.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { throw LocalLLMError.emptyPrompt }

        guard let model = LocalMLXModelScanner.inspect(modelDirectory), model.isRunnable else {
            throw LocalLLMError.invalidModelFolder
        }

        let container = try await ensureLoaded(model: model)
        let session = ChatSession(
            container,
            instructions: Self.systemInstructions,
            generateParameters: GenerateParameters(
                maxTokens: 420,
                temperature: 0.35,
                topP: 0.9
            )
        )

        let raw: String
        do {
            raw = try await session.respond(to: Self.userPrompt(for: prompt))
        } catch {
            throw LocalLLMError.generationFailed(error.localizedDescription)
        }

        guard let draft = Self.parsePalette(from: raw, association: prompt) else {
            throw LocalLLMError.invalidPaletteOutput
        }
        return draft
    }

    private func ensureLoaded(model: LocalMLXModel) async throws -> ModelContainer {
        let sourcePath = model.directory.standardizedFileURL.path
        if let container, loadedSourcePath == sourcePath {
            return container
        }

        unload()

        let runnable: URL
        do {
            runnable = try LocalMLXModelScanner.prepareRunnableDirectory(for: model)
        } catch {
            throw LocalLLMError.loadFailed(error.localizedDescription)
        }

        do {
            let loaded = try await loadContainer(from: runnable, multimodal: model.isMultimodal)
            container = loaded
            loadedSourcePath = sourcePath
            return loaded
        } catch {
            throw LocalLLMError.loadFailed(error.localizedDescription)
        }
    }

    private func loadContainer(from directory: URL, multimodal: Bool) async throws -> ModelContainer {
        let tokenizerLoader = #huggingFaceTokenizerLoader()

        // Palette generation is text-only. Prefer the LLM factory so Gemma3
        // folders with language_model.* weights (and skip_vision) load cleanly.
        if !multimodal {
            return try await LLMModelFactory.shared.loadContainer(
                from: directory,
                using: tokenizerLoader
            )
        }

        do {
            return try await VLMModelFactory.shared.loadContainer(
                from: directory,
                using: tokenizerLoader
            )
        } catch {
            return try await LLMModelFactory.shared.loadContainer(
                from: directory,
                using: tokenizerLoader
            )
        }
    }

    private static let systemInstructions = """
    You design color palettes for product and brand work.
    Reply with ONLY one JSON object, no markdown fences, no commentary.
    Schema:
    {"name":"short palette title","colors":[{"name":"role","hex":"#RRGGBB"}]}
    Rules:
    - 5 to 8 colors
    - each hex must be #RRGGBB
    - names are short roles (primary, secondary, accent, neutral, surface, highlight, text)
    - colors must express the user's association / mood / phrase
    """

    private static func userPrompt(for association: String) -> String {
        """
        Association: \(association)

        Return the JSON palette now.
        """
    }

    private static func parsePalette(from raw: String, association: String) -> AssociationPaletteDraft? {
        guard let data = extractJSONObject(from: raw)?.data(using: .utf8) else { return nil }

        struct Payload: Decodable {
            struct Color: Decodable {
                var name: String?
                var hex: String
                var role: String?
            }

            var name: String?
            var title: String?
            var colors: [Color]
        }

        guard let payload = try? JSONDecoder().decode(Payload.self, from: data) else { return nil }

        var drafts: [AssociationColorDraft] = []
        for (index, color) in payload.colors.enumerated() {
            guard let rgb = ColorConversion.rgb(fromHex: color.hex) else { continue }
            let label = (color.name ?? color.role)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            drafts.append(
                AssociationColorDraft(
                    name: (label?.isEmpty == false ? label! : "Color \(index + 1)"),
                    hex: ColorConversion.hex(red: rgb.r, green: rgb.g, blue: rgb.b),
                    red: rgb.r,
                    green: rgb.g,
                    blue: rgb.b
                )
            )
        }

        guard drafts.count >= 3 else { return nil }
        let title = (payload.name ?? payload.title)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return AssociationPaletteDraft(
            name: (title?.isEmpty == false ? title! : association),
            colors: Array(drafts.prefix(8)),
            association: association
        )
    }

    private static func extractJSONObject(from raw: String) -> String? {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        // Models often wrap JSON in ```json ... ``` fences.
        if trimmed.hasPrefix("```") {
            if let firstNewline = trimmed.firstIndex(of: "\n") {
                trimmed = String(trimmed[trimmed.index(after: firstNewline)...])
            }
            if let fence = trimmed.range(of: "```", options: .backwards) {
                trimmed = String(trimmed[..<fence.lowerBound])
            }
            trimmed = trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if trimmed.hasPrefix("{"), trimmed.hasSuffix("}") {
            return trimmed
        }
        guard let start = trimmed.firstIndex(of: "{"),
              let end = trimmed.lastIndex(of: "}") else {
            return nil
        }
        return String(trimmed[start...end])
    }
}
