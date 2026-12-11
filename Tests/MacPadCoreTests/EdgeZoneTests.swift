import XCTest
@testable import MacPadCore

final class EdgeZoneTests: XCTestCase {
    // Default EdgeZone(): width 0.05, cornerSize 0.08, activeArea .full.
    private let zone = EdgeZone()

    func testEdgeZones() {
        XCTAssertEqual(zone.edge(at: CGPoint(x: 0.02, y: 0.5)), .left)
        XCTAssertEqual(zone.edge(at: CGPoint(x: 0.98, y: 0.5)), .right)
        XCTAssertEqual(zone.edge(at: CGPoint(x: 0.5, y: 0.98)), .top)
        XCTAssertEqual(zone.edge(at: CGPoint(x: 0.5, y: 0.02)), .bottom)
        XCTAssertNil(zone.edge(at: CGPoint(x: 0.06, y: 0.5)))
        XCTAssertNil(zone.edge(at: CGPoint(x: 0.5, y: 0.94)))
    }

    func testCornerZones() {
        XCTAssertEqual(zone.corner(at: CGPoint(x: 0.02, y: 0.98)), .topLeft)
        XCTAssertEqual(zone.corner(at: CGPoint(x: 0.98, y: 0.98)), .topRight)
        XCTAssertEqual(zone.corner(at: CGPoint(x: 0.02, y: 0.02)), .bottomLeft)
        XCTAssertEqual(zone.corner(at: CGPoint(x: 0.98, y: 0.02)), .bottomRight)
        XCTAssertNil(zone.corner(at: CGPoint(x: 0.5, y: 0.98)))
    }

    func testEdgeChecksLeftBeforeBottom() {
        // edge() tests left before bottom, so a point in both zones reads as
        // left. The engine asks corner() first, so the ordering only shows
        // in a direct edge() call.
        XCTAssertEqual(zone.edge(at: CGPoint(x: 0.02, y: 0.02)), .left)
    }

    func testActiveAreaLimitsSidesButNotTopBottom() {
        let lowerHalf = EdgeZone(activeArea: .lowerHalf)
        XCTAssertNil(lowerHalf.edge(at: CGPoint(x: 0.02, y: 0.9)))
        XCTAssertNil(lowerHalf.edge(at: CGPoint(x: 0.98, y: 0.9)))
        XCTAssertEqual(lowerHalf.edge(at: CGPoint(x: 0.02, y: 0.4)), .left)
        // Top and bottom ignore activeArea; 0.98 is inside the top band.
        XCTAssertEqual(lowerHalf.edge(at: CGPoint(x: 0.5, y: 0.98)), .top)
        XCTAssertEqual(lowerHalf.edge(at: CGPoint(x: 0.5, y: 0.02)), .bottom)
    }
}

final class ActiveHeightTests: XCTestCase {
    func testAnyHeightLimitsSides() {
        let zone = EdgeZone(width: 0.05, activeHeight: 0.6)
        XCTAssertNil(zone.edge(at: CGPoint(x: 0.02, y: 0.65)))
        XCTAssertEqual(zone.edge(at: CGPoint(x: 0.02, y: 0.55)), .left)
        XCTAssertEqual(zone.edge(at: CGPoint(x: 0.98, y: 0.6)), .right)
    }

    func testSnapPullsToPresetsAndClamps() {
        XCTAssertEqual(ActiveArea.snap(0.73), 0.75)
        XCTAssertEqual(ActiveArea.snap(0.52), 0.5)
        XCTAssertEqual(ActiveArea.snap(0.62), 0.62, accuracy: 0.0001)
        XCTAssertEqual(ActiveArea.snap(0.05), ActiveArea.minimumHeight)
        XCTAssertEqual(ActiveArea.snap(1.4), 1)
    }

    func testPresetForHeight() {
        XCTAssertEqual(ActiveArea.preset(for: 0.5), .lowerHalf)
        XCTAssertNil(ActiveArea.preset(for: 0.62))
    }
}
