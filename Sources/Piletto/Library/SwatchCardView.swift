import AppKit
import SwiftUI

struct SwatchCardView: View {
    let item: SwatchRecord
    let isSelected: Bool
    let onSelect: () -> Void
    let onRename: () -> Void
    let onDelete: () -> Void
    @Environment(\.appLanguage) private var language

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: PilettoTheme.swatchRadius, style: .continuous)
                        .fill(item.swiftUIColor)
                        .frame(height: 80)
                        .overlay {
                            RoundedRectangle(cornerRadius: PilettoTheme.swatchRadius, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                        }

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, Color.accentColor)
                            .font(.system(size: 17, weight: .semibold))
                            .padding(8)
                            .accessibilityHidden(true)
                    } else {
                        // Ellipsis only — no Menu chevron; sits inset on the swatch, not on the card border.
                        Menu {
                            Button(L10n.t("rename", language: language), action: onRename)
                            Button(L10n.t("delete_swatch", language: language), role: .destructive, action: onDelete)
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.primary)
                                .frame(width: 28, height: 28)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .padding(8)
                        .help(L10n.t("rename", language: language))
                    }
                }

                Text(item.hex)
                    .font(.system(.caption, design: .monospaced).weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(item.hasCustomName ? item.displayName : "—")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(12)
            .background(Color.primary.opacity(isSelected ? 0.07 : 0.035))
            .clipShape(.rect(cornerRadius: PilettoTheme.radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: PilettoTheme.radius, style: .continuous)
                    .strokeBorder(
                        isSelected ? Color.accentColor : Color.primary.opacity(0.06),
                        lineWidth: isSelected ? 2 : 1
                    )
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(L10n.t("rename", language: language), action: onRename)
            Button(L10n.t("delete_swatch", language: language), role: .destructive, action: onDelete)
        }
        .accessibilityLabel(item.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
