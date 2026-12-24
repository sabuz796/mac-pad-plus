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

    init() {
        // The system-wide element sets the timeout for every AX call in the
        // process; a per-element timeout skips the child elements we query.
        // A busy browser must not stall the main thread for long.
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.2)
    }

    private func frontBrowser() -> (app: AXUIElement, bundleID: String, pid: pid_t)? {
        guard AXIsProcessTrusted(),
              let app = NSWorkspace.shared.frontmostApplication,
              let bundleID = app.bundleIdentifier,
              browsers.contains(bundleID) else {
            return nil
        }
        return (AXUIElementCreateApplication(app.processIdentifier), bundleID, app.processIdentifier)
    }

    /// Returns false when the front app is not a browser showing YouTube or
    /// Accessibility is off, so the caller can change track instead.
    func skip(forward: Bool, seconds: Int) -> Bool {
        guard let front = frontBrowser() else { return false }
        let element = front.app
        guard YouTubeTarget.accepts(
            windowTitle: focusedWindowTitle(element),
            focusedRole: focusedRole(element)
        ) else {
            return false
        }
        let presses = YouTubeTarget.seekPresses(seconds: seconds)
        for _ in 0..<presses.tens {
            post(key: forward ? forwardKey : backKey, to: front.pid)
        }
        for _ in 0..<presses.fives {
            post(key: forward ? rightArrow : leftArrow, to: front.pid)
        }
        return true
    }

    /// Presses an arrow key in the page in front, on any site but YouTube,
    /// which `skip` handles. `jump` is the seconds skipped on a Facebook reel,
    /// and nil elsewhere: there one press jumps as far as the site decides.
    func pressArrow(forward: Bool, seconds: Int, soundSources: [String]?) -> (pressed: Bool, jump: Int?) {
        guard let front = frontBrowser() else { return (false, nil) }
        let url = focusedURL(front.app)
        guard YouTubeTarget.acceptsArrows(
            url: url,
            focusedRole: focusedRole(front.app),
            browser: front.bundleID,
            soundSources: soundSources
        ) else {
            return (false, nil)
        }
        let reelPresses = YouTubeTarget.reelPresses(url: url, seconds: seconds)
        for _ in 0..<(reelPresses ?? 1) {
            post(key: forward ? rightArrow : leftArrow, to: front.pid)
        }
        return (true, reelPresses.map { $0 * 10 })
    }

    /// Toggles the video in the browser tab in front, when it is YouTube or
    /// a Facebook video and no other app makes sound. Nil: the caller sends
    /// the system command. `.noTarget`: nothing was sent and nothing should be.
    func playPause(soundSources: [String]?) -> YouTubeTarget.PlayPauseKey? {
        guard let front = frontBrowser() else { return nil }
        let element = front.app
        guard let key = YouTubeTarget.playPauseKey(
            windowTitle: focusedWindowTitle(element),
            url: focusedURL(element),
            focusedRole: focusedRole(element),
            browser: front.bundleID,
            soundSources: soundSources
        ) else {
            return nil
        }
        switch key {
        case .k: post(key: kKey, to: front.pid)
        case .space: post(key: spaceKey, to: front.pid)
        case .noTarget: break
        }
        return key
    }

    /// True when the front browser shows Facebook and only it makes sound:
    /// the system skip would do nothing there.
    func cannotSkip(soundSources: [String]?) -> Bool {
        guard let front = frontBrowser() else { return false }
        return YouTubeTarget.cannotSkip(
            url: focusedURL(front.app),
            browser: front.bundleID,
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
