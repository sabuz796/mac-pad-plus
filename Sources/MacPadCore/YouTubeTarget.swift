/// Decides whether a browser window may receive YouTube's seek keys
/// (L forward, J back). Browsers ignore the system skip commands, so the
/// bottom swipe skips YouTube by sending these keys to the browser instead.
public enum YouTubeTarget {
    /// Focused roles where a typed letter would land as text.
    static let textRoles: Set<String> = ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"]

    /// `windowTitle` is the browser's focused window title, which names the
    /// active tab. `focusedRole` is the focused element's role, or nil when
    /// the browser does not report one.
    public static func accepts(windowTitle: String?, focusedRole: String?) -> Bool {
        guard let windowTitle,
              windowTitle.contains("- YouTube"),
              !windowTitle.contains("YouTube Music") else {
            return false
        }
        if let focusedRole, textRoles.contains(focusedRole) {
            return false
        }
        return true
    }

    public enum PlayPauseKey: Equatable { case k, space }

    /// The system play/pause goes to whichever tab the browser picks, often
    /// not the one in front. YouTube's K and Facebook's Space (owner tested)
    /// reach the tab in front. Nil: use the system command.
    public static func playPauseKey(windowTitle: String?, focusedRole: String?) -> PlayPauseKey? {
        if accepts(windowTitle: windowTitle, focusedRole: focusedRole) { return .k }
        guard let windowTitle, windowTitle.contains("Facebook") else { return nil }
        if let focusedRole, textRoles.contains(focusedRole) { return nil }
        return .space
    }

    /// Facebook's player has no seek keys and ignores the system skip, so a
    /// swipe there does nothing and must not claim "Next". True only when all
    /// sound comes from the front browser, so a music app behind it still gets
    /// Next. `soundSources` holds bundle IDs, nil when macOS cannot tell.
    public static func cannotSkip(windowTitle: String?, browser: String, soundSources: [String]?) -> Bool {
        guard let windowTitle, windowTitle.contains("Facebook"),
              let soundSources, !soundSources.isEmpty else {
            return false
        }
        // Firefox plays from its own process (measured). Chrome helpers and
        // Safari's WebKit processes are inferred, not measured.
        return soundSources.allSatisfy {
            $0.hasPrefix(browser) || (browser == "com.apple.Safari" && $0.hasPrefix("com.apple.WebKit"))
        }
    }

    /// YouTube's keys seek 10 s (L, J) and 5 s (arrows), so a skip amount is
    /// sent as presses of each: 15 s is one 10 and one 5.
    public static func seekPresses(seconds: Int) -> (tens: Int, fives: Int) {
        (seconds / 10, (seconds % 10) / 5)
    }
}
