import AppKit
import SwiftUI

final class OnboardingWindow: NSObject, NSWindowDelegate {
    private let window: NSWindow
    var onClose: (() -> Void)?

    var isVisible: Bool {
        window.isVisible
    }

    init(
        model: AppModel,
        store: SettingsStore,
        permission: PermissionGate,
        onFinish: @escaping () -> Void,
        onSkip: @escaping () -> Void
    ) {
        let view = OnboardingView(
            model: model,
            store: store,
            permission: permission,
            onFinish: onFinish,
            onSkip: onSkip
        )
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 480),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        super.init()
        window.title = "Welcome to MacPad+"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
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

    func close() {
        window.close()
    }

    func windowWillClose(_ notification: Notification) {
        onClose?()
    }
}
