import AppKit
import SwiftUI

final class SettingsWindow {
    private let window: NSWindow

    init(
        store: SettingsStore,
        model: AppModel,
        onLaunchAtLoginChange: @escaping (Bool) -> Void
    ) {
        // A toolbar tab controller gives the standard Mac settings frame:
        // one toolbar button per pane, and the window title follows the pane.
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar
        for (index, section) in SettingsView.sections.enumerated() {
            let pane = NSHostingController(rootView: SettingsView(
                store: store,
                model: model,
                onLaunchAtLoginChange: onLaunchAtLoginChange,
                initialTab: index
            ))
            pane.title = section.name
            pane.preferredContentSize = SettingsView.paneSize(tab: index)
            let item = NSTabViewItem(viewController: pane)
            item.label = section.name
            item.image = NSImage(systemSymbolName: section.icon, accessibilityDescription: section.name)
            tabs.addTabViewItem(item)
        }

        window = NSWindow(contentViewController: tabs)
        // Settings open fast with Command-Comma, so they need no minimize
        // button, and each pane has a fixed size, so no resizing.
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.center()
    }

    /// Shown, so its map is kept live. Occlusion is not checked: it updates
    /// after the window opens and would stop the watch at once.
    var isOnScreen: Bool {
        window.isVisible
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}
