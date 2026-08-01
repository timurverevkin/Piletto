import KeyboardShortcuts
import SwiftUI

struct SettingsView: View {
    @Environment(\.appLanguage) private var language
    @AppStorage(AppStorageKey.defaultCopyFormat) private var defaultFormatRaw = ColorFormat.hex.rawValue
    @AppStorage(AppStorageKey.appLanguage) private var languageRaw = AppLanguage.english.rawValue
    @AppStorage(AppStorageKey.cmykICCProfilePath) private var cmykProfilePath = ICCProfileInfo.genericPath
    @AppStorage(AppStorageKey.localLLMModelPath) private var localLLMModelPath = ""
    @AppStorage(AppStorageKey.hideFromDock) private var hideFromDock = false
    @State private var openAtLogin = LoginItemService.isEnabled
    @State private var loginItemError: String?
    @State private var profiles: [ICCProfileInfo] = []

    private var languageBinding: Binding<AppLanguage> {
        Binding(
            get: { AppLanguage(rawValue: languageRaw) ?? .english },
            set: { newValue in
                languageRaw = newValue.rawValue
                L10n.setLanguage(newValue)
            }
        )
    }

    private var selectedProfile: ICCProfileInfo? {
        ICCProfileService.selectedProfile()
    }

    var body: some View {
        Form {
            Section {
                LabeledContent(L10n.t("keyboard_shortcut", language: language)) {
                    KeyboardShortcuts.Recorder(for: .sampleColor)
                }
                Text(L10n.t("keyboard_shortcut_help", language: language))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Picker(L10n.t("default_copy_format", language: language), selection: $defaultFormatRaw) {
                    ForEach(ColorFormat.allCases) { format in
                        Text(L10n.t(format.localizationKey, language: language))
                            .tag(format.rawValue)
                    }
                }
            }

            Section {
                Picker(L10n.t("cmyk_profile", language: language), selection: Binding(
                    get: { cmykProfilePath },
                    set: { newValue in
                        if newValue == "__choose_other__" {
                            if let custom = ICCProfileService.chooseCustomProfile() {
                                cmykProfilePath = custom.url.path
                                profiles = ICCProfileService.installedCMYKProfiles()
                                if !profiles.contains(where: { $0.url.path == custom.url.path }) {
                                    profiles.append(custom)
                                }
                            }
                            return
                        }
                        cmykProfilePath = newValue
                        if let match = profiles.first(where: { $0.id == newValue || $0.url.path == newValue }) {
                            ICCProfileService.setSelectedProfile(match)
                        } else if newValue == ICCProfileInfo.genericPath,
                                  let generic = profiles.first(where: { $0.id == ICCProfileInfo.genericPath }) {
                            ICCProfileService.setSelectedProfile(generic)
                        }
                    }
                )) {
                    ForEach(profiles) { profile in
                        Text(profileLabel(profile)).tag(profile.url.path)
                    }
                    Text(L10n.t("cmyk_choose_other", language: language)).tag("__choose_other__")
                }

                Text(L10n.t("cmyk_profile_help", language: language))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                LabeledContent(L10n.t("cmyk_ink_limit", language: language)) {
                    if let limit = selectedProfile?.inkLimitPercent {
                        Text("\(limit)%")
                            .foregroundStyle(.secondary)
                    } else {
                        Text(L10n.t("cmyk_ink_limit_unknown", language: language))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                Toggle(L10n.t("hide_from_dock", language: language), isOn: Binding(
                    get: { hideFromDock },
                    set: { newValue in
                        hideFromDock = newValue
                        DockVisibilityService.setHiddenFromDock(newValue)
                    }
                ))
                Text(L10n.t("hide_from_dock_help", language: language))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle(L10n.t("open_at_login", language: language), isOn: Binding(
                    get: { openAtLogin },
                    set: { newValue in
                        do {
                            openAtLogin = try LoginItemService.setEnabled(newValue)
                            loginItemError = nil
                        } catch {
                            openAtLogin = LoginItemService.isEnabled
                            loginItemError = error.localizedDescription
                        }
                    }
                ))
                Text(L10n.t("open_at_login_help", language: language))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let loginItemError {
                    Text(loginItemError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section {
                Picker(L10n.t("language", language: language), selection: languageBinding) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.displayName).tag(language)
                    }
                }
            }

            Section {
                LabeledContent(L10n.t("llm_model", language: language)) {
                    Text(localModelLabel)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.trailing)
                }
                HStack {
                    Button(L10n.t(localLLMModelPath.isEmpty ? "llm_choose" : "llm_change", language: language)) {
                        if let url = LocalMLXModelScanner.chooseModelDirectory() {
                            localLLMModelPath = url.path
                        }
                    }
                    if !localLLMModelPath.isEmpty {
                        Button(L10n.t("llm_clear", language: language), role: .destructive) {
                            localLLMModelPath = ""
                            Task { await LocalLLMService.shared.unload() }
                        }
                    }
                }
                Text(L10n.t("llm_model_help", language: language))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 480, height: 560)
        .navigationTitle(L10n.t("settings", language: language))
        .onAppear {
            profiles = ICCProfileService.installedCMYKProfiles()
            if let selected = ICCProfileService.selectedProfile() {
                cmykProfilePath = selected.url.path
            }
        }
    }

    private func profileLabel(_ profile: ICCProfileInfo) -> String {
        if let limit = profile.inkLimitPercent {
            return "\(profile.displayName) · ≤\(limit)%"
        }
        return profile.displayName
    }

    private var localModelLabel: String {
        guard !localLLMModelPath.isEmpty else {
            return L10n.t("llm_model_none", language: language)
        }
        if let model = LocalMLXModelScanner.inspect(URL(fileURLWithPath: localLLMModelPath)),
           model.isRunnable {
            return model.displayName
        }
        return L10n.t("llm_error_invalid_model", language: language)
    }
}
