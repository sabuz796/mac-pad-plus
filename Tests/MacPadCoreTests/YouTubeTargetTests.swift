import XCTest
@testable import MacPadCore

final class YouTubeTargetTests: XCTestCase {
    func testYouTubeWatchPageInEachBrowserIsAccepted() {
        XCTAssertTrue(YouTubeTarget.accepts(windowTitle: "Lofi beats - YouTube — Mozilla Firefox", focusedRole: "AXWebArea"))
        XCTAssertTrue(YouTubeTarget.accepts(windowTitle: "Lofi beats - YouTube", focusedRole: "AXGroup"))
        XCTAssertTrue(YouTubeTarget.accepts(windowTitle: "Lofi beats - YouTube - Google Chrome", focusedRole: nil))
    }

    func testOtherPagesAreRejected() {
        XCTAssertFalse(YouTubeTarget.accepts(windowTitle: "Inbox - Gmail", focusedRole: "AXWebArea"))
        XCTAssertFalse(YouTubeTarget.accepts(windowTitle: nil, focusedRole: nil))
        XCTAssertFalse(YouTubeTarget.accepts(windowTitle: "", focusedRole: nil))
    }

    let reel = "https://www.facebook.com/reel/1685112919826976"
    let fx = "org.mozilla.firefox"

    func testFacebookWithOnlyTheBrowserPlayingCannotSkip() {
        XCTAssertTrue(YouTubeTarget.cannotSkip(url: reel, browser: fx, soundSources: [fx]))
        XCTAssertTrue(YouTubeTarget.cannotSkip(url: "https://www.facebook.com/", browser: "com.google.Chrome", soundSources: ["com.google.Chrome.helper"]))
        XCTAssertTrue(YouTubeTarget.cannotSkip(url: "https://m.facebook.com/watch/?v=1", browser: "com.apple.Safari", soundSources: ["com.apple.WebKit.GPU"]))
    }

    func testAMusicAppBehindFacebookStillGetsNext() {
        XCTAssertFalse(YouTubeTarget.cannotSkip(url: reel, browser: fx, soundSources: [fx, "com.spotify.client"]))
    }

    func testOtherPagesOrUnknownSoundKeepNext() {
        // A page about Facebook is not Facebook: only the address counts.
        XCTAssertFalse(YouTubeTarget.cannotSkip(url: "https://www.bbc.com/news/facebook-fined", browser: fx, soundSources: [fx]))
        XCTAssertFalse(YouTubeTarget.cannotSkip(url: "https://notfacebook.com/reel/1", browser: fx, soundSources: [fx]))
        XCTAssertFalse(YouTubeTarget.cannotSkip(url: nil, browser: fx, soundSources: [fx]))
        // Before macOS 14.2 the sound sources are unknown, and an empty list means none was found.
        XCTAssertFalse(YouTubeTarget.cannotSkip(url: reel, browser: fx, soundSources: nil))
        XCTAssertFalse(YouTubeTarget.cannotSkip(url: reel, browser: fx, soundSources: []))
    }

    private func key(_ title: String?, _ url: String?, role: String? = "AXWebArea", sources: [String]? = ["org.mozilla.firefox"]) -> YouTubeTarget.PlayPauseKey? {
        YouTubeTarget.playPauseKey(windowTitle: title, url: url, focusedRole: role, browser: fx, soundSources: sources)
    }

    func testPlayPauseGoesToTheTabInFront() {
        XCTAssertEqual(key("Lofi beats - YouTube — Mozilla Firefox", "https://www.youtube.com/watch?v=1"), .k)
        XCTAssertEqual(key("Facebook — Mozilla Firefox", reel), .space)
        XCTAssertEqual(key("Facebook", "https://www.facebook.com/watch/?v=1"), .space)
        XCTAssertEqual(key("Facebook", "https://www.facebook.com/someone/videos/123"), .space)
        // Paused: nothing plays, so the tab in front resumes.
        XCTAssertEqual(key("Facebook", reel, sources: []), .space)
    }

    func testAMusicAppKeepsPlayPause() {
        // Spotify plays: the double-tap pauses it, not the tab in front.
        XCTAssertNil(key("Lofi beats - YouTube", "https://www.youtube.com/watch?v=1", sources: ["com.spotify.client"]))
        XCTAssertNil(key("Facebook", reel, sources: [fx, "com.apple.Music"]))
    }

    func testFacebookPagesWithoutAPlayerUseTheSystemCommand() {
        // Space would scroll the feed or a page that only mentions Facebook.
        XCTAssertNil(key("Facebook", "https://www.facebook.com/"))
        XCTAssertNil(key("Facebook fined - BBC News", "https://www.bbc.com/news/facebook-fined"))
        XCTAssertNil(key("Facebook", nil))
    }

    func testFacebookFeedWithNothingPlayingSendsNothing() {
        // The system command would start a video in another tab (owner's test).
        XCTAssertEqual(key("Facebook", "https://www.facebook.com/", sources: []), .noTarget)
        // Something else plays or nothing is known: the system command as before.
        XCTAssertNil(key("Facebook", "https://www.facebook.com/", sources: ["com.spotify.client"]))
        XCTAssertNil(key("Facebook", "https://www.facebook.com/", sources: nil))
    }

    func testPlayPauseElsewhereUsesTheSystemCommand() {
        XCTAssertNil(key("Spotify – Web Player", "https://open.spotify.com/"))
        XCTAssertNil(key("Song - YouTube Music", "https://music.youtube.com/watch?v=1"))
        XCTAssertNil(key(nil, nil, role: nil))
    }

    func testPlayPauseKeyNeverTypesIntoAField() {
        XCTAssertNil(key("Lofi beats - YouTube", "https://www.youtube.com/watch?v=1", role: "AXTextArea"))
        XCTAssertNil(key("Facebook", reel, role: "AXTextField"))
    }

    func testYouTubeMusicIsRejected() {
        // YouTube Music has no J/L seek keys, so the letter would do nothing useful.
        XCTAssertFalse(YouTubeTarget.accepts(windowTitle: "Song - YouTube Music", focusedRole: "AXWebArea"))
    }

    func testTextFocusBlocksTheKey() {
        // A focused search box or comment field would receive the letter as text.
        for role in ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"] {
            XCTAssertFalse(
                YouTubeTarget.accepts(windowTitle: "Lofi beats - YouTube", focusedRole: role),
                role
            )
        }
    }
}

final class YouTubeSeekTests: XCTestCase {
    func testSeekPressesMakeTheAmount() {
        XCTAssertEqual(YouTubeTarget.seekPresses(seconds: 10).tens, 1)
        XCTAssertEqual(YouTubeTarget.seekPresses(seconds: 10).fives, 0)
        XCTAssertEqual(YouTubeTarget.seekPresses(seconds: 15).tens, 1)
        XCTAssertEqual(YouTubeTarget.seekPresses(seconds: 15).fives, 1)
        XCTAssertEqual(YouTubeTarget.seekPresses(seconds: 30).tens, 3)
        XCTAssertEqual(YouTubeTarget.seekPresses(seconds: 30).fives, 0)
    }

    // MARK: Arrow keys on other sites

    private let firefox = "org.mozilla.firefox"

    private func arrows(_ url: String?, role: String? = "AXWebArea", sound: [String]? = ["org.mozilla.firefox"]) -> Bool {
        YouTubeTarget.acceptsArrows(url: url, focusedRole: role, browser: firefox, soundSources: sound)
    }

    func testArrowsGoToAnySiteWhenOnlyTheBrowserPlays() {
        XCTAssertTrue(arrows("https://vimeo.com/1234"))
        XCTAssertTrue(arrows("https://www.netflix.com/watch/1"))
        XCTAssertTrue(arrows("http://example.org/video"))
        XCTAssertTrue(arrows("https://vimeo.com/1234", role: nil))
    }

    func testArrowsNeedAWebPageInFocus() {
        XCTAssertFalse(arrows(nil), "focus is in the toolbar")
        XCTAssertFalse(arrows("about:preferences"))
        XCTAssertFalse(arrows("file:///tmp/a.html"))
    }

    func testArrowsNeverMoveATextCursor() {
        for role in ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"] {
            XCTAssertFalse(arrows("https://vimeo.com/1234", role: role))
        }
    }

    func testArrowsStayAwayWhenAnotherAppOrNothingPlays() {
        XCTAssertFalse(arrows("https://vimeo.com/1234", sound: ["com.spotify.client"]))
        XCTAssertFalse(arrows("https://vimeo.com/1234", sound: [firefox, "com.spotify.client"]))
        XCTAssertFalse(arrows("https://vimeo.com/1234", sound: []))
        XCTAssertFalse(arrows("https://vimeo.com/1234", sound: nil), "macOS cannot tell who plays")
    }

    func testMusicSitesKeepNextAndPrevious() {
        XCTAssertFalse(arrows("https://open.spotify.com/album/1"))
        XCTAssertFalse(arrows("https://music.youtube.com/watch?v=1"))
        XCTAssertFalse(arrows("https://music.apple.com/us/album/1"))
        XCTAssertTrue(arrows("https://notmusic.apple.com.example.org/"))
    }

    func testReelsFollowTheSkipAmountInStepsOfTen() {
        let reel = "https://www.facebook.com/reel/1"
        XCTAssertEqual(YouTubeTarget.reelPresses(url: reel, seconds: 10), 1)
        XCTAssertEqual(YouTubeTarget.reelPresses(url: reel, seconds: 15), 1, "15 is not possible, so 10")
        XCTAssertEqual(YouTubeTarget.reelPresses(url: reel, seconds: 30), 3)
        XCTAssertNil(YouTubeTarget.reelPresses(url: "https://vimeo.com/1234", seconds: 10))
        XCTAssertNil(YouTubeTarget.reelPresses(url: "https://example.org/reel/1", seconds: 10))
        XCTAssertNil(YouTubeTarget.reelPresses(url: nil, seconds: 10))
    }

    func testOnFacebookOnlyReelsGetArrows() {
        XCTAssertTrue(arrows("https://www.facebook.com/reel/1"))
        XCTAssertFalse(arrows("https://www.facebook.com/reel/1", role: "AXTextArea"), "typing a comment")
        XCTAssertFalse(arrows("https://www.facebook.com/watch/?v=1"))
        XCTAssertFalse(arrows("https://www.facebook.com/"))
    }
}
