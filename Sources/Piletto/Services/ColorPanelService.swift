import AppKit
import Foundation

/// Presents the shared macOS color panel with an “Add” accessory control.
@MainActor
final class ColorPanelService: NSObject {
    static let shared = ColorPanelService()

    private var onAdd: ((NSColor) -> Void)?
    private let addButton = NSButton(frame: .zero)

    private override init() {
        super.init()
        addButton.bezelStyle = .rounded
        addButton.controlSize = .regular
        addButton.target = self
        addButton.action = #selector(addClicked)
        addButton.setButtonType(.momentaryPushIn)
        addButton.setContentHuggingPriority(.required, for: .horizontal)
        addButton.setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    func present(addTitle: String, initialColor: NSColor? = nil, onAdd: @escaping (NSColor) -> Void) {
        self.onAdd = onAdd
        addButton.title = addTitle
        addButton.sizeToFit()

        let panel = NSColorPanel.shared
        panel.showsAlpha = true
        panel.isContinuous = true
        panel.accessoryView = addButton
        if let initialColor {
            panel.color = initialColor
        }
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func addClicked() {
        onAdd?(NSColorPanel.shared.color)
    }
}
