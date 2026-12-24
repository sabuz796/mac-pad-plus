import Foundation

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

    /// `noTarget`: send nothing, the tab in front has no player.
    public enum PlayPauseKey: Equatable { case k, space, noTarget }

    /// The system play/pause goes to whichever tab the browser picks, often
    /// not the one in front. YouTube's K and Facebook's Space (owner tested)
    /// reach the tab in front. Nil: use the system command, also when another
    /// app makes sound, so a double-tap still pauses the music.
    public static func playPauseKey(
        windowTitle: String?,
        url: String?,
        focusedRole: String?,
        browser: String,
        soundSources: [String]?
    ) -> PlayPauseKey? {
        if let focusedRole, textRoles.contains(focusedRole) { return nil }
        if let soundSources, soundSources.contains(where: { !isFrom(browser, $0) }) { return nil }
        if accepts(windowTitle: windowTitle, focusedRole: focusedRole) { return .k }
        // Only a page with a player: on the feed, Space scrolls.
        guard let url = facebookURL(url) else { return nil }
        let path = url.path
        if path.hasPrefix("/reel") || path.hasPrefix("/watch") || path.contains("/videos/") { return .space }
        // Nothing plays, so the system command could only start a video in
        // another tab (owner's test). Playing, it pauses what plays.
        return soundSources?.isEmpty == true ? .noTarget : nil
    }

    /// Outside reels, Facebook's player has no seek keys and ignores the system
    /// skip, so a swipe there does nothing and must not claim "Next". True only when all
    /// sound comes from the front browser, so a music app behind it still gets
    /// Next. `soundSources` holds bundle IDs, nil when macOS cannot tell.
    public static func cannotSkip(url: String?, browser: String, soundSources: [String]?) -> Bool {
        guard facebookURL(url) != nil, let soundSources, !soundSources.isEmpty else {
            return false
        }
        return soundSources.allSatisfy { isFrom(browser, $0) }
    }

    /// Whether a swipe may press an arrow key in the page in front, which skips
    /// in most web players (owner's choice: any site, not a list). No page says
    /// whether it does, so this only rules out the known wrong cases.
    public static func acceptsArrows(url: String?, focusedRole: String?, browser: String, soundSources: [String]?) -> Bool {
        if let focusedRole, textRoles.contains(focusedRole) { return false }
        // On Facebook, only reels react to the arrows (owner tested).
        if let facebook = facebookURL(url), !facebook.path.hasPrefix("/reel") { return false }
        guard let url, let page = URL(string: url),
              let scheme = page.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = page.host?.lowercased(), !musicHosts.contains(host),
              let soundSources, !soundSources.isEmpty else {
            return false
        }
        return soundSources.allSatisfy { isFrom(browser, $0) }
    }

    /// How often to press an arrow on a Facebook reel, where each press jumps
    /// 10 s (owner measured), so 15 s becomes 10. Nil on any other page.
    public static func reelPresses(url: String?, seconds: Int) -> Int? {
        guard let page = facebookURL(url), page.path.hasPrefix("/reel") else { return nil }
        return max(1, seconds / 10)
    }

    /// Players where a swipe means the next song, which the system command does.
    static let musicHosts: Set<String> = ["music.youtube.com", "open.spotify.com", "music.apple.com"]

    /// The address, when it is on Facebook. The title is not enough: any page
    /// can mention Facebook.
    static func facebookURL(_ url: String?) -> URL? {
        guard let url, let parsed = URL(string: url), let host = parsed.host?.lowercased(),
              host == "facebook.com" || host.hasSuffix(".facebook.com") else {
            return nil
        }
        return parsed
    }

    /// Firefox plays from its own process (measured). Chrome helpers and
    /// Safari's WebKit processes are inferred, not measured.
    static func isFrom(_ browser: String, _ source: String) -> Bool {
        source.hasPrefix(browser) || (browser == "com.apple.Safari" && source.hasPrefix("com.apple.WebKit"))
    }

    /// YouTube's keys seek 10 s (L, J) and 5 s (arrows), so a skip amount is
    /// sent as presses of each: 15 s is one 10 and one 5.
    public static func seekPresses(seconds: Int) -> (tens: Int, fives: Int) {
        (seconds / 10, (seconds % 10) / 5)
    }
}
