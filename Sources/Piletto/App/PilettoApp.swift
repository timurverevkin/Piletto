import AppKit
import KeyboardShortcuts
import SwiftUI

@main
struct PilettoApp: App {
    @NSApplicationDelegateAdaptor(PilettoAppDelegate.self) private var appDelegate
    @State private var appState = AppState()
    @AppStorage(AppStorageKey.appLanguage) private var languageRaw = AppLanguage.english.rawValue
    @State private var didRegisterHotkey = false

    private var language: AppLanguage {
        AppLanguage(rawValue: languageRaw) ?? .english
    }

    var body: some Scene {
        Window("Piletto", id: PilettoWindowID.library) {
            Group {
                if appState.languageChooserNeeded {
                    LanguageGateView(appState: appState) {
                        appState.bootstrap()
                    }
                    .frame(minWidth: 420, minHeight: 320)
                } else {
                    LibraryView(appState: appState)
                }
            }
            .environment(\.appLanguage, language)
            .onAppear {
                if !appState.languageChooserNeeded {
                    appState.bootstrap()
                }
                registerHotkeyIfNeeded()
            }
        }
        .defaultSize(width: 1100, height: 700)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu(L10n.t("library", language: language)) {
                Button(L10n.t("sample", language: language)) {
                    Task { await appState.sampleAndStore() }
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])

                Button(L10n.t("color_panel", language: language)) {
                    appState.openColorPanel()
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])

                Button(L10n.t("association_title", language: language)) {
                    appState.showAssociationSheet = true
                }
                .keyboardShortcut("g", modifiers: [.command, .shift])

                Button(L10n.t("image_palette_choose", language: language)) {
                    appState.chooseImageForPalette()
                }
                .keyboardShortcut("i", modifiers: [.command, .shift])

                Button(L10n.t("image_palette_paste", language: language)) {
                    appState.pasteFromClipboard()
                }
                .keyboardShortcut("v", modifiers: [.command, .shift])

                Divider()

                Button(L10n.t("show_in_finder", language: language)) {
                    appState.library.revealInFinder()
                }
                Button(L10n.t("reload", language: language)) {
                    appState.library.reloadFromDisk()
                }
            }
        }

        MenuBarExtra {
            MenuBarView(appState: appState)
                .environment(\.appLanguage, language)
                .onAppear {
                    if !appState.languageChooserNeeded {
                        appState.bootstrap()
                    }
                    registerHotkeyIfNeeded()
                }
        } label: {
            Image(systemName: "eyedropper.halffull")
                .symbolRenderingMode(.monochrome)
                .fontWeight(.medium)
                .accessibilityLabel("Piletto")
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(\.appLanguage, language)
                .environment(\.locale, language.locale)
        }
    }

    private func registerHotkeyIfNeeded() {
        guard !didRegisterHotkey else { return }
        didRegisterHotkey = true
        KeyboardShortcuts.onKeyUp(for: .sampleColor) {
            Task { @MainActor in
                await appState.sampleAndStore()
            }
        }
    }
}

final class PilettoAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        DockVisibilityService.apply()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // Dock click / reopen: show library even when running as accessory.
        if !flag {
            NSApp.activate(ignoringOtherApps: true)
            for window in NSApp.windows where window.identifier?.rawValue == PilettoWindowID.library {
                window.makeKeyAndOrderFront(nil)
                return true
            }
        }
        return true
    }
}
