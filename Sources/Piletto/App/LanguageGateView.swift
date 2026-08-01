import SwiftUI

struct LanguageGateView: View {
    @Bindable var appState: AppState
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: 28) {
            Image(systemName: "eyedropper.halffull")
                .font(.system(size: 40, weight: .medium))
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Text("Piletto")
                .font(.system(size: 32, weight: .semibold))
                .tracking(-0.4)

            Text("\(L10n.t("choose_language", language: .english))  ·  \(L10n.t("choose_language", language: .russian))")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                languageButton(.english)
                languageButton(.russian)
            }
            .frame(maxWidth: 320)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }

    private func languageButton(_ language: AppLanguage) -> some View {
        Button {
            L10n.setLanguage(language)
            appState.languageChooserNeeded = false
            onContinue()
        } label: {
            Text(language.displayName)
                .font(.body.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .accessibilityLabel(language.displayName)
    }
}
