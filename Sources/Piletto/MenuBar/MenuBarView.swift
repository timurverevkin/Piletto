import AppKit
import SwiftUI

struct MenuBarView: View {
    @Bindable var appState: AppState
    @Environment(\.appLanguage) private var language
    @Environment(\.openWindow) private var openWindow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppStorageKey.defaultCopyFormat) private var defaultFormatRaw = ColorFormat.hex.rawValue

    private var defaultFormat: ColorFormat {
        ColorFormat(rawValue: defaultFormatRaw) ?? .hex
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 8) {
                sampleButton
                colorPanelButton
            }

            if appState.isSampling {
                Text(L10n.t("sampling", language: language))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if let latest = appState.library.lastSampled {
                lastSampledBlock(latest)
            }

            if let value = appState.lastCopiedValue, let format = appState.lastCopiedFormat {
                copiedBanner(format: format, value: value)
                    .transition(.opacity)
            }

            Divider().opacity(0.5)

            Button {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: PilettoWindowID.library)
            } label: {
                Label(L10n.t("open_library", language: language), systemImage: "square.grid.2x2")
                    .symbolRenderingMode(.monochrome)
                    .fontWeight(.medium)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
        }
        .padding(14)
        .frame(width: PilettoTheme.popoverWidth)
        .animation(reduceMotion ? .easeInOut(duration: 0.12) : .spring(response: 0.3, dampingFraction: 1), value: appState.copiedFlashToken)
    }

    private var sampleButton: some View {
        Button {
            Task { await appState.sampleAndStore() }
        } label: {
            Label {
                Text(L10n.t("sample", language: language))
            } icon: {
                Image(systemName: "eyedropper.halffull")
                    .symbolRenderingMode(.monochrome)
                    .fontWeight(.medium)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .disabled(appState.isSampling)
        .accessibilityLabel(L10n.t("sample", language: language))
    }

    private var colorPanelButton: some View {
        Button {
            appState.openColorPanel()
        } label: {
            Label {
                Text(L10n.t("color_panel", language: language))
            } icon: {
                Image(systemName: "paintpalette")
                    .symbolRenderingMode(.monochrome)
                    .fontWeight(.medium)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .accessibilityLabel(L10n.t("color_panel", language: language))
    }

    private func lastSampledBlock(_ item: SwatchRecord) -> some View {
        let value = ColorConversion.string(for: item, format: defaultFormat)
        let copied = appState.lastCopiedFormat == defaultFormat

        return VStack(alignment: .leading, spacing: 6) {
            Text(L10n.t("last_sampled", language: language))
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            Button {
                appState.copy(item, format: defaultFormat)
            } label: {
                HStack(spacing: 10) {
                    ColorSwatchView(color: item.swiftUIColor, size: 32)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.t(defaultFormat.localizationKey, language: language))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                        Text(value)
                            .font(.system(.callout, design: .monospaced))
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)

                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .symbolRenderingMode(.monochrome)
                }
                .padding(8)
                .background(Color.primary.opacity(0.04))
                .clipShape(.rect(cornerRadius: PilettoTheme.radius, style: .continuous))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.t(defaultFormat.copyLabelKey, language: language))
        }
    }

    private func copiedBanner(format: ColorFormat, value: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 12, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.secondary)
            Text("\(L10n.t("copied", language: language)) · \(L10n.t(format.localizationKey, language: language))")
                .font(.caption.weight(.medium))
            Text(value)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.06))
        .clipShape(.rect(cornerRadius: PilettoTheme.radius, style: .continuous))
    }
}
