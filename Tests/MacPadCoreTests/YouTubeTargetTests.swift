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
