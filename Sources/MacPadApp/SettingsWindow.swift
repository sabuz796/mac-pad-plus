import AppKit
import SwiftUI

final class SettingsWindow: NSObject, NSWindowDelegate {
    private let window: NSWindow
    var onClose: (() -> Void)?

    var isVisible: Bool {
        window.isVisible
    }

    init(
        store: SettingsStore,
        model: AppModel,
        onLaunchAtLoginChange: @escaping (Bool) -> Void
    ) {
        let view = SettingsView(
            store: store,
            model: model,
            onLaunchAtLoginChange: onLaunchAtLoginChange
        )
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 520),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        super.init()
        window.title = "MacPad+ Settings"
        window.contentView = NSHostingView(rootView: view)
        window.isReleasedWhenClosed = false
        window.center()
        window.delegate = self
    }

    func show() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        onClose?()
    }
}
