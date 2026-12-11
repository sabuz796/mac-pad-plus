import AppKit
import Combine
import SwiftUI

/// Menu bar item plus an owned panel (no NSPopover): the panel opens,
/// positions, and closes entirely through this controller, so the icon
/// click always toggles it deterministically.
final class StatusItemController: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    var isPanelOpen: Bool { panel.isVisible }

    private let panel = NSPanel(
        contentRect: NSRect(x: 0, y: 0, width: 320, height: 380),
        styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered,
        defer: false
    )

    private let model: AppModel
    private let store: SettingsStore
    private let onOpenSettings: () -> Void
    private let onQuit: () -> Void
    private let onToggle: (Bool) -> Void
    private let onPause: (Bool) -> Void

    private var setupWatch: AnyCancellable?
    private var outsideClickMonitor: Any?
    private var localClickMonitor: Any?

    init(
        model: AppModel,
        store: SettingsStore,
        onOpenSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void,
        onToggle: @escaping (Bool) -> Void,
        onPause: @escaping (Bool) -> Void
    ) {
        self.model = model
        self.store = store
        self.onOpenSettings = onOpenSettings
        self.onQuit = onQuit
        self.onToggle = onToggle
        self.onPause = onPause
        super.init()
        configureStatusItem()
        configurePanel()
        // The setup card can appear or go while the panel is open (Try Again,
        // a grant), so refit the panel and keep its top under the menu bar.
        setupWatch = model.$gestureAvailable.combineLatest(model.$permissionGranted)
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refitPanel() }
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        button.image = makeIcon()
        button.imagePosition = .imageOnly
        button.toolTip = "MacPad+"
        button.target = self
        button.action = #selector(statusItemClicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    func show() {
        statusItem.isVisible = true
    }

    private func makeIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            NSColor.black.setStroke()
            let outline = NSBezierPath(
                roundedRect: NSRect(x: 1.5, y: 3, width: 15, height: 12),
                xRadius: 3,
                yRadius: 3
            )
            outline.lineWidth = 1.4
            outline.stroke()

            NSColor.black.setFill()
            NSBezierPath(
                roundedRect: NSRect(x: 3.5, y: 5.5, width: 1.8, height: 7),
                xRadius: 0.9,
                yRadius: 0.9
            ).fill()
            NSBezierPath(
                roundedRect: NSRect(x: 12.7, y: 5.5, width: 1.8, height: 7),
                xRadius: 0.9,
                yRadius: 0.9
            ).fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    private func configurePanel() {
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
    }

    private func panelContent() -> MenuBarView {
        MenuBarView(
            model: model,
            store: store,
            onToggle: onToggle,
            onSettings: { [weak self] in
                self?.closePanel()
                self?.onOpenSettings()
            },
            onQuit: onQuit
        )
    }

    func togglePanel() {
        if panel.isVisible {
            closePanel()
        } else {
            openPanel()
        }
    }

    @objc private func statusItemClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showMenu()
        } else {
            togglePanel()
        }
    }

    private func openPanel() {
        let hosting = NSHostingController(rootView: panelContent())
        panel.contentView = hosting.view
        // Fit the panel to its SwiftUI content before placing it.
        let contentSize = hosting.view.fittingSize
        panel.setContentSize(NSSize(width: max(320, contentSize.width), height: max(300, contentSize.height)))

        positionPanel()
        panel.orderFrontRegardless()
        onPause(true)
        installClickMonitors()

        guard let panelView = panel.contentView else { return }
        panelView.alphaValue = 0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            panelView.animator().alphaValue = 1
        }
    }

    private func refitPanel() {
        guard panel.isVisible, let view = panel.contentView else { return }
        view.layoutSubtreeIfNeeded()
        let size = view.fittingSize
        panel.setContentSize(NSSize(width: max(320, size.width), height: max(300, size.height)))
        positionPanel()
    }

    func closePanel() {
        onPause(false)
        removeClickMonitors()
        panel.orderOut(nil)
    }

    private func positionPanel() {
        guard let button = statusItem.button,
              let buttonWindow = button.window else {
            return
        }

        let buttonRect = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let screen = NSScreen.screens.first(where: {
            NSMouseInRect(NSEvent.mouseLocation, $0.frame, false)
        }) ?? NSScreen.main

        guard let screen else { return }
        let visible = screen.visibleFrame

        let width = panel.frame.width
        let height = panel.frame.height
        var x = buttonRect.midX - width / 2
        x = max(visible.minX + 8, min(x, visible.maxX - width - 8))
        let y = buttonRect.minY - height - 4

        panel.setFrameOrigin(NSPoint(x: x, y: max(visible.minY + 4, y)))
    }

    private func statusItemRect() -> CGRect {
        guard let button = statusItem.button,
              let window = button.window else {
            return .zero
        }
        let rect = window.convertToScreen(button.convert(button.bounds, to: nil))
        return rect.insetBy(dx: -6, dy: -6)
    }

    @objc private func menuOpenSettings() {
        closePanel()
        onOpenSettings()
    }

    @objc private func menuQuit() {
        onQuit()
    }

    private func showMenu() {
        guard let button = statusItem.button else { return }
        let menu = NSMenu()

        let settings = NSMenuItem(title: "Settings…", action: #selector(menuOpenSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit MacPad+", action: #selector(menuQuit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
    }

    private func installClickMonitors() {
        removeClickMonitors()

        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                // A click on the status item is seen here too: it is going
                // to toggle the panel through the button action. Never
                // close from the monitor when the pointer is on the icon.
                if self.statusItemRect().contains(NSEvent.mouseLocation) {
                    return
                }
                self.closePanel()
            }
        }

        localClickMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            guard let self, self.panel.isVisible else { return event }
            if statusItemRect().contains(NSEvent.mouseLocation) {
                return event
            }
            if event.window !== self.panel {
                self.closePanel()
            }
            return event
        }
    }

    private func removeClickMonitors() {
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
        }
        if let localClickMonitor {
            NSEvent.removeMonitor(localClickMonitor)
        }
        outsideClickMonitor = nil
        localClickMonitor = nil
    }

    deinit {
        removeClickMonitors()
    }
}
