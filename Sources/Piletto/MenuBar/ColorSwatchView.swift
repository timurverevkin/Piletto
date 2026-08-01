import SwiftUI

struct ColorSwatchView: View {
    let color: Color
    var size: CGFloat = 28

    var body: some View {
        RoundedRectangle(cornerRadius: PilettoTheme.swatchRadius, style: .continuous)
            .fill(color)
            .frame(width: size, height: size)
            .overlay {
                RoundedRectangle(cornerRadius: PilettoTheme.swatchRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.18), lineWidth: 1)
            }
            .accessibilityHidden(true)
    }
}
