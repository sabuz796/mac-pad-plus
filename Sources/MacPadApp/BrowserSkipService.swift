import AppKit
import ApplicationServices
import MacPadCore

/// Skips 10, 15 or 30 s in YouTube by sending YouTube's own seek keys
/// (L and J for 10 s, the arrows for 5 s) to the browser in front when it shows YouTube. A browser in the background never
/// takes the swipe, so the music app still gets it. Browsers ignore the
/// MediaRemote skip commands.
final class BrowserSkipService {
    private let browsers = ["org.mozilla.firefox", "com.apple.Safari", "com.google.Chrome", "com.brave.Browser"]
    private let forwardKey: CGKeyCode = 0x25 // L
    private let backKey: CGKeyCode = 0x26 // J
    private let rightArrow: CGKeyCode = 0x7C
    private let leftArrow: CGKeyCode = 0x7B
    private let kKey: CGKeyCode = 0x28
    private let spaceKey: CGKeyCode = 0x31

    /// Returns false when the front app is not a browser showing YouTube or
    /// Accessibility is off, so the caller can change track instead.
    func skip(forward: Bool, seconds: Int) -> Bool {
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
        let presses = YouTubeTarget.seekPresses(seconds: seconds)
        for _ in 0..<presses.tens {
            post(key: forward ? forwardKey : backKey, to: app.processIdentifier)
        }
        for _ in 0..<presses.fives {
            post(key: forward ? rightArrow : leftArrow, to: app.processIdentifier)
        }
        return true
    }

    /// Toggles the video in the browser tab in front, when it is YouTube or
    /// a Facebook video and no other app makes sound. Nil: the caller sends
    /// the system command. `.noTarget`: nothing was sent and nothing should be.
    func playPause(soundSources: [String]?) -> YouTubeTarget.PlayPauseKey? {
        guard AXIsProcessTrusted(),
              let app = NSWorkspace.shared.frontmostApplication,
              let bundleID = app.bundleIdentifier,
              browsers.contains(bundleID) else {
            return nil
        }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.2)
        guard let key = YouTubeTarget.playPauseKey(
            windowTitle: focusedWindowTitle(element),
            url: focusedURL(element),
            focusedRole: focusedRole(element),
            browser: bundleID,
            soundSources: soundSources
        ) else {
            return nil
        }
        switch key {
        case .k: post(key: kKey, to: app.processIdentifier)
        case .space: post(key: spaceKey, to: app.processIdentifier)
        case .noTarget: break
        }
        return key
    }

    /// True when the front browser shows Facebook and only it makes sound:
    /// the system skip would do nothing there.
    func cannotSkip(soundSources: [String]?) -> Bool {
        guard AXIsProcessTrusted(),
              let app = NSWorkspace.shared.frontmostApplication,
              let bundleID = app.bundleIdentifier,
              browsers.contains(bundleID) else {
            return false
        }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.2)
        return YouTubeTarget.cannotSkip(
            url: focusedURL(element),
            browser: bundleID,
            soundSources: soundSources
        )
    }

    private func focusedWindowTitle(_ app: AXUIElement) -> String? {
        guard let window = attribute(app, kAXFocusedWindowAttribute) else { return nil }
        return attribute(window as! AXUIElement, kAXTitleAttribute) as? String
    }

    /// The address of the page in front: the focused element's web area
    /// holds it. Nil when focus is outside the page, such as the toolbar.
    private func focusedURL(_ app: AXUIElement) -> String? {
        guard var element = attribute(app, kAXFocusedUIElementAttribute).map({ $0 as! AXUIElement }) else {
            return nil
        }
        // A page is rarely more than a few dozen levels deep; the cap keeps a
        // broken tree from stalling the swipe.
        for _ in 0..<40 {
            AXUIElementSetMessagingTimeout(element, 0.2)
            if attribute(element, kAXRoleAttribute) as? String == "AXWebArea" {
                let url = attribute(element, kAXURLAttribute)
                return (url as? URL)?.absoluteString ?? (url as? String)
            }
            guard let parent = attribute(element, kAXParentAttribute) else { return nil }
            element = parent as! AXUIElement
        }
        return nil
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
            // A held required key (Require a key) must not turn L into another shortcut.
            event.flags = []
            event.postToPid(pid)
        }
    }
}
