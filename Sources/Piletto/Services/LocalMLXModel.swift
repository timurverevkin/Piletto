import AppKit
import Foundation

/// Describes a local on-disk MLX model the user picked.
struct LocalMLXModel: Equatable, Sendable {
    var directory: URL
    var displayName: String
    var modelType: String
    var isMultimodal: Bool
    /// True when the folder is a VLM-shaped Gemma3 checkpoint with `skip_vision`.
    var prefersTextOnlyRuntime: Bool
    var hasTokenizer: Bool
    var hasWeights: Bool

    var isRunnable: Bool {
        hasTokenizer && hasWeights && !modelType.isEmpty
    }
}

enum LocalMLXModelScanner {
    static func inspect(_ directory: URL) -> LocalMLXModel? {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: directory.path, isDirectory: &isDir), isDir.boolValue else {
            return nil
        }

        let configURL = directory.appendingPathComponent("config.json")
        guard let data = try? Data(contentsOf: configURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        let modelType = (json["model_type"] as? String) ?? ""
        let visionConfig = json["vision_config"] as? [String: Any]
        let skipVision = (visionConfig?["skip_vision"] as? Bool) == true
        let prefersTextOnlyRuntime = skipVision && (modelType == "gemma3" || modelType.hasPrefix("gemma3"))
        let isMultimodal = !prefersTextOnlyRuntime && (
            visionConfig != nil
                || ((json["architectures"] as? [String])?.contains {
                    $0.localizedCaseInsensitiveContains("ConditionalGeneration")
                } ?? false)
        )

        let hasTokenizer = fm.fileExists(
            atPath: directory.appendingPathComponent("tokenizer.json").path
        )
        let hasWeights =
            fm.fileExists(atPath: directory.appendingPathComponent("model.safetensors").path)
            || ((try? fm.contentsOfDirectory(atPath: directory.path)) ?? [])
                .contains { $0.hasSuffix(".safetensors") }

        return LocalMLXModel(
            directory: directory,
            displayName: cleanedDisplayName(directory.lastPathComponent),
            modelType: modelType,
            isMultimodal: isMultimodal,
            prefersTextOnlyRuntime: prefersTextOnlyRuntime,
            hasTokenizer: hasTokenizer,
            hasWeights: hasWeights
        )
    }

    /// Stage a runnable folder when the on-disk layout needs processor configs
    /// (VLM) or a flattened Gemma3 text config (`skip_vision`).
    static func prepareRunnableDirectory(for model: LocalMLXModel) throws -> URL {
        let fm = FileManager.default
        let root = model.directory

        if model.prefersTextOnlyRuntime {
            return try stageTextOnlyGemma3(from: root)
        }

        let hasProcessor =
            fm.fileExists(atPath: root.appendingPathComponent("processor_config.json").path)
            || fm.fileExists(atPath: root.appendingPathComponent("preprocessor_config.json").path)

        if hasProcessor || !model.isMultimodal {
            return root
        }

        guard model.modelType == "gemma3" || model.modelType.hasPrefix("gemma3") else {
            return root
        }

        let stage = try makeStageDirectory(for: root)
        try symlinkModelContents(from: root, into: stage)
        try writeGemma3ProcessorConfigs(into: stage)
        return stage
    }

    @MainActor
    static func chooseModelDirectory() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.message = L10n.t("llm_choose_folder_message")
        panel.prompt = L10n.t("llm_choose")
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }

    /// Flatten nested `text_config` and fill Gemma3-4B defaults so LLMModelFactory
    /// matches the quantized weight shapes (8 heads / 4 KV heads).
    private static func stageTextOnlyGemma3(from root: URL) throws -> URL {
        let stage = try makeStageDirectory(for: root, suffix: "-text")
        try symlinkModelContents(from: root, into: stage)

        let configURL = root.appendingPathComponent("config.json")
        let data = try Data(contentsOf: configURL)
        guard var json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return root
        }

        var text = (json["text_config"] as? [String: Any]) ?? [:]
        text["model_type"] = text["model_type"] ?? "gemma3_text"
        // Official Gemma3 4B defaults used by MLXVLM when fields are omitted.
        if text["num_attention_heads"] == nil { text["num_attention_heads"] = 8 }
        if text["num_key_value_heads"] == nil { text["num_key_value_heads"] = 4 }
        if text["head_dim"] == nil { text["head_dim"] = 256 }
        if text["query_pre_attn_scalar"] == nil { text["query_pre_attn_scalar"] = 256 }
        if text["rms_norm_eps"] == nil { text["rms_norm_eps"] = 1.0e-6 }
        if text["rope_theta"] == nil { text["rope_theta"] = 1_000_000.0 }
        if text["rope_local_base_freq"] == nil { text["rope_local_base_freq"] = 10_000.0 }
        if text["rope_traditional"] == nil { text["rope_traditional"] = false }
        if text["sliding_window_pattern"] == nil { text["sliding_window_pattern"] = 6 }
        if text["max_position_embeddings"] == nil { text["max_position_embeddings"] = 131_072 }
        if text["vocab_size"] == nil {
            text["vocab_size"] = json["vocab_size"] ?? 262_208
        }

        // Promote nested text config to top-level for LLMModelFactory.
        for (key, value) in text {
            json[key] = value
        }
        json["model_type"] = "gemma3_text"
        json.removeValue(forKey: "text_config")
        json.removeValue(forKey: "vision_config")
        json.removeValue(forKey: "architectures")

        let stagedConfig = try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
        // Replace symlink with a real file so we don't mutate the user's model.
        let dest = stage.appendingPathComponent("config.json")
        if FileManager.default.fileExists(atPath: dest.path) {
            try FileManager.default.removeItem(at: dest)
        }
        try stagedConfig.write(to: dest, options: .atomic)
        return stage
    }

    private static func makeStageDirectory(for root: URL, suffix: String = "") throws -> URL {
        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Piletto/ModelRuntime", isDirectory: true)
        let stage = support.appendingPathComponent(stableID(for: root) + suffix, isDirectory: true)
        try fm.createDirectory(at: stage, withIntermediateDirectories: true)
        return stage
    }

    private static func symlinkModelContents(from root: URL, into stage: URL) throws {
        let fm = FileManager.default
        let contents = try fm.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        for item in contents {
            let dest = stage.appendingPathComponent(item.lastPathComponent)
            if fm.fileExists(atPath: dest.path) { continue }
            try fm.createSymbolicLink(at: dest, withDestinationURL: item)
        }
    }

    private static func writeGemma3ProcessorConfigs(into stage: URL) throws {
        let processor = """
        {
          "image_seq_length": 256,
          "processor_class": "Gemma3Processor"
        }
        """
        let preprocessor = """
        {
          "do_normalize": true,
          "do_rescale": true,
          "do_resize": true,
          "image_mean": [0.5, 0.5, 0.5],
          "image_processor_type": "Gemma3ImageProcessor",
          "image_seq_length": 256,
          "image_std": [0.5, 0.5, 0.5],
          "processor_class": "Gemma3Processor",
          "resample": 2,
          "rescale_factor": 0.00392156862745098,
          "size": { "height": 896, "width": 896 }
        }
        """
        try Data(processor.utf8).write(
            to: stage.appendingPathComponent("processor_config.json"),
            options: .atomic
        )
        try Data(preprocessor.utf8).write(
            to: stage.appendingPathComponent("preprocessor_config.json"),
            options: .atomic
        )
    }

    private static func cleanedDisplayName(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: "mlx-community__", with: "")
            .replacingOccurrences(of: "__", with: "/")
            .replacingOccurrences(of: "_", with: "-")
    }

    private static func stableID(for url: URL) -> String {
        let encoded = Data(url.standardizedFileURL.path.utf8).base64EncodedString()
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "+", with: "-")
        return String(encoded.prefix(48))
    }
}
