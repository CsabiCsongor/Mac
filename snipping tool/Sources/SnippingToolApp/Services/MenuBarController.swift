import AppKit

/// Persistent macOS Menu Bar (Status Bar) controller.
/// Left-clicking the scissors icon immediately starts a new snip with zero keyboard input.
/// Right-clicking opens a quick menu for mode selection, opening the window, or quitting.
@MainActor
final class MenuBarController: NSObject {
    private let statusItem: NSStatusItem
    private weak var viewModel: SnipViewModel?

    init(viewModel: SnipViewModel) {
        self.viewModel = viewModel
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "scissors", accessibilityDescription: "Snipping Tool")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "Click to take a snip (Right-click for options)"
            button.target = self
            button.action = #selector(handleStatusItemClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            viewModel?.startNewSnip()
            return
        }

        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showContextMenu()
        } else {
            // Single left-click: start snipping immediately without touching the keyboard!
            viewModel?.startNewSnip()
        }
    }

    private func showContextMenu() {
        guard let viewModel else { return }
        let menu = NSMenu()

        let newItem = NSMenuItem(title: "New Snip", action: #selector(triggerNewSnip), keyEquivalent: "")
        newItem.target = self
        menu.addItem(newItem)

        let modeMenu = NSMenu()
        for mode in CaptureMode.allCases {
            let item = NSMenuItem(title: mode.rawValue, action: #selector(selectMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.state = (viewModel.captureMode == mode) ? .on : .off
            modeMenu.addItem(item)
        }
        let modeParent = NSMenuItem(title: "Capture Mode", action: nil, keyEquivalent: "")
        modeParent.submenu = modeMenu
        menu.addItem(modeParent)

        menu.addItem(.separator())

        let instantItem = NSMenuItem(
            title: "Start Snip on Launch / Dock Click",
            action: #selector(toggleInstantCapture),
            keyEquivalent: ""
        )
        instantItem.target = self
        instantItem.state = viewModel.instantCaptureOnLaunch ? .on : .off
        menu.addItem(instantItem)

        let openItem = NSMenuItem(title: "Open Snipping Tool Window", action: #selector(openMainWindow), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Snipping Tool", action: #selector(quitApp), keyEquivalent: "")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func triggerNewSnip() {
        viewModel?.startNewSnip()
    }

    @objc private func selectMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = CaptureMode(rawValue: raw) else { return }
        viewModel?.captureMode = mode
    }

    @objc private func toggleInstantCapture() {
        viewModel?.instantCaptureOnLaunch.toggle()
    }

    @objc private func openMainWindow() {
        viewModel?.showMainWindow()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
