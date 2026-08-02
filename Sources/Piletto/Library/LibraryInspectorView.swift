import AppKit
import SwiftUI

struct LibraryInspectorView: View {
    @Bindable var appState: AppState
    var onDeleteSwatch: (SwatchRecord) -> Void
    @Environment(\.appLanguage) private var language
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var notesDraft = ""

    private var swatch: SwatchRecord? { appState.selectedSwatch }
    private var palette: PaletteRecord? {
        guard let id = swatch?.id else { return nil }
        return appState.library.paletteContaining(swatchID: id)
    }

    var body: some View {
        Group {
            if let swatch {
                ScrollView {
                    swatchDetail(swatch)
                        .padding(18)
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "paintpalette")
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .symbolRenderingMode(.monochrome)
                    Text(L10n.t("select_swatch", language: language))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .controlBackgroundColor))
        .onChange(of: swatch?.id) { _, _ in
            notesDraft = swatch?.notes ?? ""
        }
        .onAppear {
            notesDraft = swatch?.notes ?? ""
        }
    }

    @ViewBuilder
    private func swatchDetail(_ item: SwatchRecord) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            RoundedRectangle(cornerRadius: PilettoTheme.radius, style: .continuous)
                .fill(item.swiftUIColor)
                .frame(height: 132)
                .overlay {
                    RoundedRectangle(cornerRadius: PilettoTheme.radius, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text(item.displayName)
                    .font(.title3.weight(.semibold))
                    .tracking(-0.2)
                    .lineLimit(2)

                Button {
                    appState.copy(item, format: .hex)
                } label: {
                    HStack(spacing: 8) {
                        Text(item.hex)
                            .font(.system(.body, design: .monospaced).weight(.medium))
                        Image(systemName: appState.lastCopiedFormat == .hex ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.primary.opacity(0.05))
                    .clipShape(.capsule)
                }
                .buttonStyle(.plain)
                .help(L10n.t("copy_hex", language: language))
                .accessibilityLabel(L10n.t("copy_hex", language: language))
            }

            VStack(spacing: 0) {
                ForEach(ColorFormat.allCases) { format in
                    formatRow(item, format: format)
                    if format != ColorFormat.allCases.last {
                        Divider()
                            .opacity(0.35)
                            .padding(.leading, 12)
                    }
                }
            }
            .background(Color.primary.opacity(0.04))
            .clipShape(.rect(cornerRadius: PilettoTheme.radius, style: .continuous))

            VStack(alignment: .leading, spacing: 10) {
                metaRow(L10n.t("captured", language: language), value: formattedDate(item.createdAt))
                metaRow(L10n.t("palette", language: language), value: palette?.name ?? "—")
                metaRow(L10n.t("source", language: language), value: sourceLabel(for: item.source))

                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("notes", language: language))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField(L10n.t("notes_placeholder", language: language), text: $notesDraft, axis: .vertical)
                        .lineLimit(2...4)
                        .textFieldStyle(.plain)
                        .padding(12)
                        .background(Color.primary.opacity(0.04))
                        .clipShape(.rect(cornerRadius: PilettoTheme.radius, style: .continuous))
                        .onChange(of: notesDraft) { _, newValue in
                            appState.library.updateNotes(swatchID: item.id, notes: newValue)
                        }
                }
            }

            Button(role: .destructive) {
                onDeleteSwatch(item)
            } label: {
                Label(L10n.t("delete_swatch", language: language), systemImage: "trash")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.bordered)
            .tint(.red)
            .clipShape(.capsule)

            if let value = appState.lastCopiedValue, let format = appState.lastCopiedFormat {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                    Text("\(L10n.t("copied", language: language)) · \(L10n.t(format.localizationKey, language: language))")
                        .font(.caption.weight(.medium))
                    Text(value)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.12) : .spring(response: 0.3, dampingFraction: 1), value: appState.copiedFlashToken)
    }

    private func formatRow(_ item: SwatchRecord, format: ColorFormat) -> some View {
        let value = ColorConversion.string(for: item, format: format)
        let copied = appState.lastCopiedFormat == format && appState.lastCopiedValue == value
        let cmykDetail: CMYKValues? = format == .cmyk ? ColorConversion.cmyk(for: item) : nil

        return Button {
            appState.copy(item, format: format)
        } label: {
            HStack(alignment: .center, spacing: 10) {
                Text(L10n.t(format.localizationKey, language: language))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: PilettoTheme.formatLabelWidth, alignment: .leading)

                VStack(alignment: .leading, spacing: 2) {
                    Text(value)
                        .font(.system(.caption, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    if let cmykDetail {
                        Text(cmykDetail.detailCaption)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 16)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, format == .cmyk ? 8 : 9)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(L10n.t(format.copyLabelKey, language: language))
        .accessibilityLabel(L10n.t(format.copyLabelKey, language: language))
        .accessibilityValue(cmykDetail.map { "\(value). \($0.detailCaption)" } ?? value)
    }

    private func metaRow(_ title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 78, alignment: .leading)
            Text(value)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
            Spacer(minLength: 0)
        }
    }

    private func sourceLabel(for source: String) -> String {
        switch source {
        case "association":
            L10n.t("source_association", language: language)
        case "image":
            L10n.t("source_image", language: language)
        case "colorPanel", "drop":
            L10n.t("source_color_panel", language: language)
        default:
            L10n.t("source_eyedropper", language: language)
        }
    }

    private func formattedDate(_ date: Date) -> String {
        let time = date.formatted(date: .omitted, time: .shortened)
        if Calendar.current.isDateInToday(date) {
            return String(format: L10n.t("today_at", language: language), time)
        }
        return date.formatted(date: .abbreviated, time: .shortened)
    }
}
