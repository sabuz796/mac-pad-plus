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
