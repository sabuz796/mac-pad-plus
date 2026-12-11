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

    /// YouTube's keys seek 10 s (L, J) and 5 s (arrows), so a skip amount is
    /// sent as presses of each: 15 s is one 10 and one 5.
    public static func seekPresses(seconds: Int) -> (tens: Int, fives: Int) {
        (seconds / 10, (seconds % 10) / 5)
    }
}
