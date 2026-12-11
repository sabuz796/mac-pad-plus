import AppKit
import ApplicationServices
import MacPadCore

/// System actions for the corner slots.
enum SystemActions {
    private static let lock = NSLock()
    private static var running: [Process] = []

    static func lockScreen() -> Bool {
        guard AXIsProcessTrusted() else { return false }
        let source = CGEventSource(stateID: .hidSystemState)
        // Q is virtual key 12. Control-Command-Q is the system Lock Screen shortcut.
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: 12, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: 12, keyDown: false) else {
            return false
        }
        down.flags = [.maskControl, .maskCommand]
        up.flags = [.maskControl, .maskCommand]
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
        return true
    }

    private typealias SendDockNotification = @convention(c) (CFString, UInt32) -> Void

    private static let dockNotification: SendDockNotification? = {
        let paths = [
            "/System/Library/PrivateFrameworks/CoreDock.framework/CoreDock",
            "/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices"
        ]
        for path in paths {
            guard let handle = dlopen(path, RTLD_NOW),
                  let symbol = dlsym(handle, "CoreDockSendNotification") else {
                continue
            }
            return unsafeBitCast(symbol, to: SendDockNotification.self)
        }
        return nil
    }()

    static func missionControl() -> Bool {
        guard let dockNotification else { return false }
        dockNotification("com.apple.expose.awake" as CFString, 0)
        return true
    }

    static func showDesktop() -> Bool {
        guard let dockNotification else { return false }
        dockNotification("com.apple.showdesktop.awake" as CFString, 0)
        return true
    }

    /// `onFailure` runs when the app is gone or refuses to open; the call itself returns at once.
    static func openApp(atPath path: String, onFailure: @escaping () -> Void) -> Bool {
        guard !path.isEmpty, FileManager.default.fileExists(atPath: path) else { return false }
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: .init()) { _, error in
            if error != nil { onFailure() }
        }
        return true
    }

    static func sleepMac(onFailure: @escaping () -> Void) -> Bool {
        // The Apple menu path: loginwindow reaches real sleep even right after
        // a touch, where pmset only reaches dark wake. pmset stays as fallback
        // in case the Apple event is refused.
        run("/bin/sh", ["-c", "/usr/bin/osascript -e 'tell application \"loginwindow\" to «event aevtslep»' || /usr/bin/pmset sleepnow"], onFailure: onFailure)
    }

    static func screenSaver(onFailure: @escaping () -> Void) -> Bool {
        run("/usr/bin/open", ["-a", "/System/Library/CoreServices/ScreenSaverEngine.app"], onFailure: onFailure)
    }

    static func screenshot() -> Bool {
        // Open the system selection UI instead of spawning screencapture:
        // the system owns that UI, so this app needs no Screen Recording grant.
        postKeyCombo(
            keyCode: 21,
            modifiers: NSEvent.ModifierFlags([.command, .shift]).rawValue
        )
    }

    /// `onFailure` runs when the shortcut is missing or fails; launching the
    /// tool alone does not mean the shortcut ran.
    static func runShortcut(_ name: String, onFailure: @escaping () -> Void) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        // A leading dash would be read as an option by the shortcuts tool.
        guard !trimmed.isEmpty, !trimmed.hasPrefix("-") else { return false }
        return run("/usr/bin/shortcuts", ["run", trimmed], onFailure: onFailure)
    }

    static func postKeyCombo(keyCode: Int, modifiers: UInt) -> Bool {
        guard AXIsProcessTrusted(), (0...127).contains(keyCode) else { return false }
        let all = NSEvent.ModifierFlags(rawValue: modifiers)
            .intersection([.control, .option, .shift, .command])
        guard KeyComboRule.allows(character: KeyComboRecorder.shortcutCharacter(for: keyCode), modifiers: all.rawValue) else { return false }
        let flags = CGEventFlags(rawValue: UInt64(all.rawValue))
        let source = CGEventSource(stateID: .hidSystemState)

        // Post the modifier keys themselves. Some system hotkeys, the screenshot
        // one included, ignore a key event that carries flags but no modifier press.
        var keys: [CGKeyCode] = []
        if all.contains(.control) { keys.append(59) }
        if all.contains(.option) { keys.append(58) }
        if all.contains(.command) { keys.append(55) }
        if all.contains(.shift) { keys.append(56) }

        for key in keys {
            CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true)?.post(tap: .cghidEventTap)
        }
        if let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(keyCode), keyDown: true) {
            down.flags = flags
            down.post(tap: .cghidEventTap)
        }
        if let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(keyCode), keyDown: false) {
            up.flags = flags
            up.post(tap: .cghidEventTap)
        }
        for key in keys.reversed() {
            CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false)?.post(tap: .cghidEventTap)
        }
        return true
    }

    private static func run(_ path: String, _ arguments: [String], onFailure: (() -> Void)? = nil) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.terminationHandler = { finished in
            if finished.terminationStatus != 0 {
                onFailure?()
            }
            lock.lock()
            running.removeAll { $0 === finished }
            lock.unlock()
        }
        lock.lock()
        running.append(process)
        lock.unlock()
        do {
            try process.run()
            return true
        } catch {
            lock.lock()
            running.removeAll { $0 === process }
            lock.unlock()
            NSLog("MacPad+ action failed: \(error)")
            return false
        }
    }
}
