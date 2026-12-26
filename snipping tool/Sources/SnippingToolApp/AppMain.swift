import SwiftUI
import AppKit

@main
struct SnippingToolApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ViewState private var viewModel = SnipViewModel()

    var body: some Scene {
        WindowGroup {
            MainWindowView(viewModel: viewModel)
                .onAppear {
                    appDelegate.attach(viewModel: viewModel)
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1040, height: 680)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Snip") {
                    viewModel.startNewSnip()
                }
                .keyboardShortcut("n", modifiers: .command)

                Divider()

                ForEach(CaptureMode.allCases) { mode in
                    Button("New \(mode.rawValue) Snip") {
                        viewModel.startNewSnip(mode: mode)
                    }
                }
            }

            CommandGroup(replacing: .saveItem) {
                Button("Save…") {
                    viewModel.saveSnip()
                }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(!viewModel.hasSnip)

                Button("Save As…") {
                    viewModel.saveSnip(forceSaveAs: true)
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(!viewModel.hasSnip)

                Divider()

                Button("Discard Snip") {
                    viewModel.discardSnip()
                }
                .keyboardShortcut(.delete, modifiers: .command)
                .disabled(!viewModel.hasSnip)
            }

            CommandGroup(replacing: .undoRedo) {
                Button("Undo") {
                    viewModel.undo()
                }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(!viewModel.canUndo)

                Button("Redo") {
                    viewModel.redo()
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!viewModel.canRedo)
            }

            CommandGroup(replacing: .pasteboard) {
                Button("Copy Snip") {
                    viewModel.copyToClipboard()
                }
                .keyboardShortcut("c", modifiers: .command)
                .disabled(!viewModel.hasSnip)
            }

            CommandMenu("View") {
                Button("Zoom In") {
                    viewModel.zoomIn()
                }
                .keyboardShortcut("+", modifiers: .command)
                .disabled(!viewModel.hasSnip)

                Button("Zoom Out") {
                    viewModel.zoomOut()
                }
                .keyboardShortcut("-", modifiers: .command)
                .disabled(!viewModel.hasSnip)

                Button("Fit to Window") {
                    viewModel.resetZoomFit()
                }
                .keyboardShortcut("0", modifiers: .command)
                .disabled(!viewModel.hasSnip)
            }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarController: MenuBarController?
    private weak var viewModel: SnipViewModel?
    private var didTriggerInitialCapture = false

    func attach(viewModel: SnipViewModel) {
        self.viewModel = viewModel
        if menuBarController == nil {
            menuBarController = MenuBarController(viewModel: viewModel)
        }
        if !didTriggerInitialCapture {
            didTriggerInitialCapture = true
            if viewModel.instantCaptureOnLaunch && !viewModel.hasSnip {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    viewModel.startNewSnip()
                }
            }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        viewModel?.handleDockReopen()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
