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

    // A side slide starts only between the corners, with a gap above and
    // below them, so a corner tap never starts a slide and the map's rails
    // stop short of the corner dots. Wide edges reach past the corner's x.
    func testSideEdgesLeaveRoomForCorners() {
        let wide = EdgeZone(width: 0.12, activeHeight: 1)
        XCTAssertNotEqual(wide.edge(at: CGPoint(x: 0.1, y: 0.05)), .left)
        XCTAssertNotEqual(wide.edge(at: CGPoint(x: 0.1, y: 0.10)), .left)
        XCTAssertEqual(wide.edge(at: CGPoint(x: 0.1, y: 0.13)), .left)
        XCTAssertEqual(wide.edge(at: CGPoint(x: 0.95, y: 0.87)), .right)
        XCTAssertNotEqual(wide.edge(at: CGPoint(x: 0.95, y: 0.90)), .right)
        // Below the side band the point belongs to the bottom strip.
        XCTAssertEqual(zone.edge(at: CGPoint(x: 0.02, y: 0.02)), .bottom)
    }

    func testSideBandIsWhatTheMapDraws() {
        let gap = EdgeZone.cornerGap
        XCTAssertEqual(EdgeZone(activeHeight: 1).sideBand.lowerBound, 0.08 + gap, accuracy: 0.0001)
        XCTAssertEqual(EdgeZone(activeHeight: 1).sideBand.upperBound, 0.92 - gap, accuracy: 0.0001)
        XCTAssertEqual(EdgeZone(activeHeight: 0.5).sideBand.upperBound, 0.5)
        // Never empty, so the map always has a rail to draw.
        XCTAssertEqual(EdgeZone(activeHeight: 0.05).sideBand.upperBound, EdgeZone(activeHeight: 0.05).sideBand.lowerBound)
    }

    func testActiveAreaLimitsSidesButNotTopBottom() {
        let lowerHalf = EdgeZone(activeHeight: ActiveArea.lowerHalf.maxY)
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

    func testTopAndBottomActiveAreasAreCentered() {
        let zone = EdgeZone(width: 0.05, topActiveWidth: 0.5, bottomActiveWidth: 0.75)
        XCTAssertEqual(zone.edge(at: CGPoint(x: 0.5, y: 0.97)), .top)
        XCTAssertEqual(zone.edge(at: CGPoint(x: 0.74, y: 0.97)), .top)
        XCTAssertNil(zone.edge(at: CGPoint(x: 0.2, y: 0.97)), "outside the middle half")
        XCTAssertNil(zone.edge(at: CGPoint(x: 0.8, y: 0.97)))
        XCTAssertEqual(zone.edge(at: CGPoint(x: 0.13, y: 0.02)), .bottom)
        XCTAssertNil(zone.edge(at: CGPoint(x: 0.10, y: 0.02)), "outside the middle 3/4")
        XCTAssertNil(zone.edge(at: CGPoint(x: 0.90, y: 0.02)))
    }

    func testFullTopAndBottomCoverTheWholeEdge() {
        let zone = EdgeZone(width: 0.05)
        XCTAssertEqual(zone.edge(at: CGPoint(x: 0.10, y: 0.97)), .top)
        XCTAssertEqual(zone.edge(at: CGPoint(x: 0.90, y: 0.02)), .bottom)
    }
}
