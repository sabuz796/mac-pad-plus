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

    func testFacebookWithOnlyTheBrowserPlayingCannotSkip() {
        let title = "Reels | Facebook — Mozilla Firefox"
        XCTAssertTrue(YouTubeTarget.cannotSkip(windowTitle: title, browser: "org.mozilla.firefox", soundSources: ["org.mozilla.firefox"]))
        XCTAssertTrue(YouTubeTarget.cannotSkip(windowTitle: "(3) Facebook", browser: "com.google.Chrome", soundSources: ["com.google.Chrome.helper"]))
        XCTAssertTrue(YouTubeTarget.cannotSkip(windowTitle: "Facebook", browser: "com.apple.Safari", soundSources: ["com.apple.WebKit.GPU"]))
    }

    func testAMusicAppBehindFacebookStillGetsNext() {
        XCTAssertFalse(YouTubeTarget.cannotSkip(windowTitle: "Facebook", browser: "org.mozilla.firefox", soundSources: ["org.mozilla.firefox", "com.spotify.client"]))
    }

    func testOtherPagesOrUnknownSoundKeepNext() {
        XCTAssertFalse(YouTubeTarget.cannotSkip(windowTitle: "Spotify – Web Player", browser: "org.mozilla.firefox", soundSources: ["org.mozilla.firefox"]))
        XCTAssertFalse(YouTubeTarget.cannotSkip(windowTitle: nil, browser: "org.mozilla.firefox", soundSources: ["org.mozilla.firefox"]))
        // Before macOS 14.2 the sound sources are unknown, and an empty list means none was found.
        XCTAssertFalse(YouTubeTarget.cannotSkip(windowTitle: "Facebook", browser: "org.mozilla.firefox", soundSources: nil))
        XCTAssertFalse(YouTubeTarget.cannotSkip(windowTitle: "Facebook", browser: "org.mozilla.firefox", soundSources: []))
    }

    func testPlayPauseGoesToTheTabInFront() {
        XCTAssertEqual(YouTubeTarget.playPauseKey(windowTitle: "Lofi beats - YouTube — Mozilla Firefox", focusedRole: "AXWebArea"), .k)
        XCTAssertEqual(YouTubeTarget.playPauseKey(windowTitle: "Facebook — Mozilla Firefox", focusedRole: "AXWebArea"), .space)
    }

    func testPlayPauseElsewhereUsesTheSystemCommand() {
        XCTAssertNil(YouTubeTarget.playPauseKey(windowTitle: "Spotify – Web Player", focusedRole: "AXWebArea"))
        XCTAssertNil(YouTubeTarget.playPauseKey(windowTitle: "Song - YouTube Music", focusedRole: "AXWebArea"))
        XCTAssertNil(YouTubeTarget.playPauseKey(windowTitle: nil, focusedRole: nil))
    }

    func testPlayPauseKeyNeverTypesIntoAField() {
        XCTAssertNil(YouTubeTarget.playPauseKey(windowTitle: "Lofi beats - YouTube", focusedRole: "AXTextArea"))
        XCTAssertNil(YouTubeTarget.playPauseKey(windowTitle: "Facebook", focusedRole: "AXTextField"))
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
}
