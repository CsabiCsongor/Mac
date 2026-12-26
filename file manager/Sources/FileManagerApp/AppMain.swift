import SwiftUI
import AppKit

@main
struct FileManagerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ViewState private var viewModel = ExplorerViewModel()

    var body: some Scene {
        WindowGroup {
            MainWindowView(viewModel: viewModel)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1240, height: 780)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Tab") {
                    viewModel.addNewTab()
                }
                .keyboardShortcut("t", modifiers: .command)

                Button("Close Tab") {
                    viewModel.closeTab(viewModel.activeTabID)
                }
                .keyboardShortcut("w", modifiers: .command)

                Divider()

                Button("New Folder") {
                    viewModel.createNewFolder()
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])

                Button("New Text Document") {
                    viewModel.createNewFile(named: "New Text Document.txt")
                }
                .keyboardShortcut("n", modifiers: [.command, .option])
            }

            CommandGroup(replacing: .pasteboard) {
                Button("Cut") {
                    viewModel.cutSelected()
                }
                .keyboardShortcut("x", modifiers: .command)

                Button("Copy") {
                    viewModel.copySelected()
                }
                .keyboardShortcut("c", modifiers: .command)

                Button("Paste") {
                    viewModel.pasteIntoCurrentDirectory()
                }
                .keyboardShortcut("v", modifiers: .command)

                Button("Duplicate") {
                    viewModel.duplicateSelected()
                }
                .keyboardShortcut("d", modifiers: .command)

                Divider()

                Button("Select All") {
                    viewModel.selectAll()
                }
                .keyboardShortcut("a", modifiers: .command)
            }

            CommandMenu("Navigate") {
                Button("Back") {
                    viewModel.goBack()
                }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(!viewModel.activeTab.canGoBack)

                Button("Forward") {
                    viewModel.goForward()
                }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(!viewModel.activeTab.canGoForward)

                Button("Up One Level") {
                    viewModel.goUp()
                }
                .keyboardShortcut(.upArrow, modifiers: .command)
                .disabled(!viewModel.activeTab.canGoUp)

                Divider()

                Button("Edit Path") {
                    viewModel.beginEditingAddressBar()
                }
                .keyboardShortcut("l", modifiers: .command)

                Button("Refresh") {
                    viewModel.reloadCurrentDirectory()
                }
                .keyboardShortcut("r", modifiers: .command)
            }

            CommandMenu("View") {
                ForEach(ViewMode.allCases) { mode in
                    Button(mode.rawValue) {
                        viewModel.viewMode = mode
                    }
                }

                Divider()

                Button(viewModel.showHiddenFiles ? "Hide Hidden Files" : "Show Hidden Files") {
                    viewModel.toggleHiddenFiles()
                }
                .keyboardShortcut(".", modifiers: [.command, .shift])

                Button(viewModel.showSidebar ? "Hide Navigation Pane" : "Show Navigation Pane") {
                    withAnimation(.snappy) { viewModel.showSidebar.toggle() }
                }
                .keyboardShortcut("s", modifiers: [.command, .option])

                Button(viewModel.showDetailsPane ? "Hide Details Pane" : "Show Details Pane") {
                    withAnimation(.snappy) { viewModel.showDetailsPane.toggle() }
                }
                .keyboardShortcut("p", modifiers: [.command, .option])
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
