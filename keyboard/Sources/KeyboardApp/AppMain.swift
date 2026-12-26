import SwiftUI
import AppKit

@main
struct KeyboardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ViewState private var viewModel = KeyboardViewModel()

    var body: some Scene {
        Window("Keyboard", id: "main-window") {
            MainWindowView(viewModel: viewModel)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1040, height: 680)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Mapping…") {
                    viewModel.openNewRuleSheet()
                }
                .keyboardShortcut("n", modifiers: .command)

                Divider()

                Button("Import Mappings (JSON)…") {
                    viewModel.importConfiguration()
                }
                Button("Export Mappings (JSON)…") {
                    viewModel.exportConfiguration()
                }
            }

            CommandMenu("Engine") {
                Button(viewModel.engineEnabled ? "Pause Keyboard Remapping" : "Resume Keyboard Remapping") {
                    viewModel.engineEnabled.toggle()
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])

                Divider()

                Button("Visual Keyboard") {
                    viewModel.selection = .visualKeyboard
                }
                .keyboardShortcut("k", modifiers: [.command, .shift])

                Button("Live Tester") {
                    viewModel.selection = .liveTester
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])
            }
        }

        // Menu Bar Companion so Keyboard stays active even if the main window is closed
        MenuBarExtra {
            MenuBarContentView(viewModel: viewModel)
        } label: {
            Image(systemName: viewModel.engineEnabled && viewModel.isTapActive ? "keyboard.fill" : "keyboard")
        }
        .menuBarExtraStyle(.menu)
    }
}

private struct MenuBarContentView: View {
    @Bindable var viewModel: KeyboardViewModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text("Keyboard • \(statusText)")
        Text("Layout: \(viewModel.layoutSnapshot.localizedName)")

        Divider()

        Button(viewModel.engineEnabled ? "Pause Remapping" : "Enable Remapping") {
            viewModel.engineEnabled.toggle()
        }

        if !viewModel.hasAccessibilityPermission {
            Button("Grant Accessibility Permission…") {
                viewModel.requestAccessibilityPermission()
            }
        }

        Divider()

        Button("Open Keyboard Window") {
            openWindow(id: "main-window")
            NSApp.activate(ignoringOtherApps: true)
        }

        Button("New Mapping…") {
            openWindow(id: "main-window")
            NSApp.activate(ignoringOtherApps: true)
            viewModel.openNewRuleSheet()
        }

        Divider()

        Button("Quit Keyboard") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q", modifiers: .command)
    }

    private var statusText: String {
        if !viewModel.hasAccessibilityPermission { return "Needs Accessibility" }
        if !viewModel.engineEnabled { return "Paused" }
        return "\(viewModel.enabledRuleCount) Active Rules"
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Enforce single instance so LaunchAgent + Dock/Spotlight never run two copies that overwrite config.json.
        let bundleID = Bundle.main.bundleIdentifier ?? "com.csabicsongor.mac.keyboard"
        let myPID = ProcessInfo.processInfo.processIdentifier
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .filter { $0.processIdentifier != myPID }
        if let existing = others.first {
            existing.activate(options: [.activateAllWindows])
            NSApp.terminate(nil)
            return
        }

        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep keyboard remapping running quietly in the menu bar when the main window is closed.
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            for window in sender.windows {
                window.makeKeyAndOrderFront(nil)
            }
        }
        sender.activate(ignoringOtherApps: true)
        return true
    }
}
