import AppKit
import ApplicationServices
import MacPadCore

/// Skips 10 s in YouTube by sending YouTube's own seek key (L or J) to the
/// browser in front when it shows YouTube. A browser in the background never
/// takes the swipe, so the music app still gets it. Browsers ignore the
/// MediaRemote skip commands.
final class BrowserSkipService {
    private let browsers = ["org.mozilla.firefox", "com.apple.Safari", "com.google.Chrome", "com.brave.Browser"]
    private let forwardKey: CGKeyCode = 0x25 // L
    private let backKey: CGKeyCode = 0x26 // J

    /// Returns false when the front app is not a browser showing YouTube or
    /// Accessibility is off, so the caller can change track instead.
    func skip(forward: Bool) -> Bool {
        guard AXIsProcessTrusted(),
              let app = NSWorkspace.shared.frontmostApplication,
              let bundleID = app.bundleIdentifier,
              browsers.contains(bundleID) else {
            return false
        }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        // A busy browser must not stall the main thread for long.
        AXUIElementSetMessagingTimeout(element, 0.2)
        guard YouTubeTarget.accepts(
            windowTitle: focusedWindowTitle(element),
            focusedRole: focusedRole(element)
        ) else {
            return false
        }
        post(key: forward ? forwardKey : backKey, to: app.processIdentifier)
        return true
    }

    private func focusedWindowTitle(_ app: AXUIElement) -> String? {
        guard let window = attribute(app, kAXFocusedWindowAttribute) else { return nil }
        return attribute(window as! AXUIElement, kAXTitleAttribute) as? String
    }

    private func focusedRole(_ app: AXUIElement) -> String? {
        guard let element = attribute(app, kAXFocusedUIElementAttribute) else { return nil }
        return attribute(element as! AXUIElement, kAXRoleAttribute) as? String
    }

    private func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
            return nil
        }
        return value
    }

    private func post(key: CGKeyCode, to pid: pid_t) {
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down) else {
                continue
            }
            // A held Fn or Option (Require Fn or Option) must not turn L into another shortcut.
            event.flags = []
            event.postToPid(pid)
        }
    }
}
