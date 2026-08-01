import AppKit
import Foundation

enum DockVisibilityService {
    static var isHiddenFromDock: Bool {
        UserDefaults.standard.bool(forKey: AppStorageKey.hideFromDock)
    }

    @MainActor
    static func apply() {
        let policy: NSApplication.ActivationPolicy = isHiddenFromDock ? .accessory : .regular
        _ = NSApp.setActivationPolicy(policy)
        if policy == .regular {
            NSApp.activate(ignoringOtherApps: false)
        }
    }

    @MainActor
    static func setHiddenFromDock(_ hidden: Bool) {
        UserDefaults.standard.set(hidden, forKey: AppStorageKey.hideFromDock)
        apply()
    }
}
