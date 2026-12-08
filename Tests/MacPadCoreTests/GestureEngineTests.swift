import XCTest
@testable import MacPadCore

final class GestureEngineTests: XCTestCase {
    private let zone = EdgeZone()

    private func frame(
        _ samples: [(Int32, TouchSample.Phase, Float, Float, Float, Float)],
        at time: Double
    ) -> TouchFrame {
        TouchFrame(
            samples: samples.map {
                TouchSample(
                    id: $0.0,
                    phase: $0.1,
                    x: $0.2,
                    y: $0.3,
                    minorAxis: $0.4,
                    majorAxis: $0.5,
                    timestamp: time
                )
            },
            timestamp: time
        )
    }

    private func assertMoved(
        _ events: [GestureEvent],
        edge: Edge,
        delta: Float,
        fine: Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        guard case let .moved(actualEdge, actualDelta, actualFine)? = events.first else {
            XCTFail("Expected moved event, got \(events)", file: file, line: line)
            return
        }
        XCTAssertEqual(actualEdge, edge, file: file, line: line)
        XCTAssertEqual(actualDelta, delta, accuracy: 0.001, file: file, line: line)
        XCTAssertEqual(actualFine, fine, file: file, line: line)
    }

    func testLeftEdgeSlide() {
        let engine = GestureEngine()
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.02, 0.5, 7.0, 7.5)], at: 1), fine: false, edges: zone),
            [.began(.left)]
        )

        let moved = engine.process(
            frame: frame([(1, .moved, 0.02, 0.62, 7.0, 7.5)], at: 1.10),
            fine: false,
            edges: zone
        )
        assertMoved(moved, edge: .left, delta: 0.07, fine: false)

        XCTAssertEqual(
            engine.process(frame: frame([(1, .ended, 0.02, 0.62, 7.0, 7.5)], at: 1.20), fine: false, edges: zone),
            [.ended(.left)]
        )
    }

    func testWarmupBlocksSmallDrift() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(1, .began, 0.02, 0.5, 7.0, 7.5)], at: 1), fine: false, edges: zone)

        // Press-deformation drift is well under 5% of the edge.
        XCTAssertEqual(
            engine.process(frame: frame([(1, .moved, 0.022, 0.53, 7.0, 7.5)], at: 1.10), fine: false, edges: zone),
            []
        )

        assertMoved(
            engine.process(frame: frame([(1, .moved, 0.022, 0.60, 7.0, 7.5)], at: 1.20), fine: false, edges: zone),
            edge: .left,
            delta: 0.05,
            fine: false
        )
    }

    func testPalmContactIsIgnored() {
        let engine = GestureEngine()
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.98, 0.98, 5.5, 11.0)], at: 1), fine: false, edges: zone),
            []
        )
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.98, 0.98, 5.5, 11.0)], at: 1.2), fine: false, edges: zone),
            []
        )
    }

    func testLightFingerSlideIsNotAPalm() {
        let engine = GestureEngine()
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.02, 0.5, 5.5, 8.0)], at: 1), fine: false, edges: zone),
            [.began(.left)]
        )
    }

    func testSmallContactIsTracked() {
        let engine = GestureEngine()
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.02, 0.5, 7.2, 7.5)], at: 1), fine: false, edges: zone),
            [.began(.left)]
        )
    }

    func testCenterStartIsIgnored() {
        let engine = GestureEngine()
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.5, 0.5, 7.0, 7.5)], at: 1), fine: false, edges: zone),
            []
        )
    }

    func testPointerMovingIntoEdgeDoesNotStartSlide() {
        let engine = GestureEngine()
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.5, 0.5, 7.0, 7.5)], at: 1), fine: false, edges: zone),
            []
        )
        XCTAssertEqual(
            engine.process(frame: frame([(1, .moved, 0.04, 0.45, 7.0, 7.5)], at: 1.10), fine: false, edges: zone),
            []
        )
        XCTAssertEqual(
            engine.process(frame: frame([(1, .ended, 0.04, 0.45, 7.0, 7.5)], at: 1.20), fine: false, edges: zone),
            []
        )
    }

    func testPointerMovingIntoBottomStripDoesNotSwipe() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(1, .began, 0.5, 0.3, 7.0, 7.5)], at: 1), fine: false, edges: zone)
        _ = engine.process(frame: frame([(1, .moved, 0.5, 0.03, 7.0, 7.5)], at: 1.05), fine: false, edges: zone)
        _ = engine.process(frame: frame([(1, .moved, 0.6, 0.03, 7.0, 7.5)], at: 1.10), fine: false, edges: zone)
        XCTAssertEqual(
            engine.process(frame: frame([(1, .ended, 0.6, 0.03, 7.0, 7.5)], at: 1.15), fine: false, edges: zone),
            []
        )
    }

    func testCancelledContactDoesNotRestartSlide() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(1, .began, 0.02, 0.5, 7.0, 7.5)], at: 1), fine: false, edges: zone)
        XCTAssertEqual(
            engine.process(frame: frame([(1, .moved, 0.035, 0.5, 7.0, 7.5)], at: 1.01), fine: false, edges: zone),
            [.cancelled]
        )
        XCTAssertEqual(
            engine.process(frame: frame([(1, .moved, 0.04, 0.5, 7.0, 7.5)], at: 1.02), fine: false, edges: zone),
            []
        )
    }

    func testHorizontalSwipeCancels() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(1, .began, 0.02, 0.5, 7.0, 7.5)], at: 1), fine: false, edges: zone)
        XCTAssertEqual(
            engine.process(frame: frame([(1, .moved, 0.10, 0.5, 7.0, 7.5)], at: 1.01), fine: false, edges: zone),
            [.cancelled]
        )
    }

    func testTwoFingersCancel() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(1, .began, 0.02, 0.5, 7.0, 7.5)], at: 1), fine: false, edges: zone)
        XCTAssertEqual(
            engine.process(
                frame: frame([(1, .moved, 0.02, 0.52, 7.0, 7.5), (2, .began, 0.02, 0.4, 7.0, 7.5)], at: 1.01),
                fine: false,
                edges: zone
            ),
            [.cancelled]
        )
    }

    func testTypingCooldown() {
        let engine = GestureEngine()
        engine.noteTyping(at: 1)
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.02, 0.5, 7.0, 7.5)], at: 1.1), fine: false, edges: zone),
            []
        )
    }

    func testTypingCancelsActiveSlide() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(1, .began, 0.02, 0.5, 7.0, 7.5)], at: 1), fine: false, edges: zone)
        engine.noteTyping(at: 1.1)
        XCTAssertEqual(
            engine.process(frame: frame([(1, .moved, 0.02, 0.52, 7.0, 7.5)], at: 1.15), fine: false, edges: zone),
            [.cancelled]
        )
    }

    func testTypingCooldownExpires() {
        let engine = GestureEngine()
        engine.noteTyping(at: 1)
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.02, 0.5, 7.0, 7.5)], at: 1.9), fine: false, edges: zone),
            [.began(.left)]
        )
    }

    func testBottomSwipe() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(1, .began, 0.5, 0.02, 7.0, 7.5)], at: 1), fine: false, edges: zone)
        _ = engine.process(frame: frame([(1, .moved, 0.6, 0.02, 7.0, 7.5)], at: 1.05), fine: false, edges: zone)
        XCTAssertEqual(
            engine.process(frame: frame([(1, .ended, 0.6, 0.02, 7.0, 7.5)], at: 1.1), fine: false, edges: zone),
            [.mediaSwipe(.next)]
        )
    }

    func testCornerDoubleTap() {
        let engine = GestureEngine()
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.98, 0.98, 7.0, 7.5)], at: 1), fine: false, edges: zone),
            []
        )
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.98, 0.98, 7.0, 7.5)], at: 1.2), fine: false, edges: zone),
            [.cornerDoubleTap(.topRight)]
        )
    }

    func testEveryCornerDoubleTap() {
        let corners: [(Corner, Float, Float)] = [
            (.topLeft, 0.02, 0.98),
            (.topRight, 0.98, 0.98),
            (.bottomLeft, 0.02, 0.02),
            (.bottomRight, 0.98, 0.02)
        ]
        for (corner, x, y) in corners {
            let engine = GestureEngine()
            XCTAssertEqual(
                engine.process(frame: frame([(1, .began, x, y, 7.0, 7.5)], at: 1), fine: false, edges: zone),
                []
            )
            XCTAssertEqual(
                engine.process(frame: frame([(1, .began, x, y, 7.0, 7.5)], at: 1.2), fine: false, edges: zone),
                [.cornerDoubleTap(corner)],
                "\(corner)"
            )
        }
    }

    // Frame times recorded from a real fast double-tap: the lift-to-touch gap
    // is 80 ms, the same as the minimum gap, and the pair used to be missed.
    func testFastRealCornerDoubleTapFires() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(2, .began, 0.02, 0.99, 7.6, 9.3)], at: 70.742), fine: false, edges: zone)
        _ = engine.process(frame: frame([(2, .moved, 0.02, 0.99, 7.6, 9.3)], at: 70.806), fine: false, edges: zone)
        _ = engine.process(frame: frame([(2, .moved, 0.02, 0.99, 0, 0)], at: 70.822), fine: false, edges: zone)
        _ = engine.process(frame: frame([(2, .ended, 0.02, 0.99, 0, 0)], at: 70.830), fine: false, edges: zone)
        XCTAssertEqual(
            engine.process(frame: frame([(2, .began, 0.02, 0.96, 7.7, 11.7)], at: 70.902), fine: false, edges: zone),
            [.cornerDoubleTap(.topLeft)]
        )
    }

    func testCornerDuplicateContactIsNotADoubleTap() {
        let engine = GestureEngine()
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.98, 0.98, 7.0, 7.5)], at: 1), fine: false, edges: zone),
            []
        )
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.98, 0.98, 7.0, 7.5)], at: 1.02), fine: false, edges: zone),
            []
        )
    }

    func testLongCornerHoldDoesNotFireDoubleTap() {
        let engine = GestureEngine()
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.98, 0.98, 7.0, 7.5)], at: 1.0), fine: false, edges: zone),
            []
        )
        XCTAssertEqual(
            engine.process(frame: frame([(1, .moved, 0.98, 0.98, 7.0, 7.5)], at: 1.05), fine: false, edges: zone),
            []
        )
        XCTAssertEqual(
            engine.process(frame: frame([(1, .moved, 0.98, 0.98, 7.0, 7.5)], at: 1.5), fine: false, edges: zone),
            []
        )
        XCTAssertEqual(
            engine.process(frame: frame([(1, .moved, 0.98, 0.98, 7.0, 7.5)], at: 2.0), fine: false, edges: zone),
            []
        )
        // The finger rested on the corner for a second, so this contact is a
        // fresh tap, not the second half of the first one.
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.98, 0.98, 7.0, 7.5)], at: 2.1), fine: false, edges: zone),
            []
        )
    }

    func testShortCornerHoldStillFiresDoubleTap() {
        let engine = GestureEngine()
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.98, 0.98, 7.0, 7.5)], at: 1.0), fine: false, edges: zone),
            []
        )
        XCTAssertEqual(
            engine.process(frame: frame([(1, .moved, 0.98, 0.98, 7.0, 7.5)], at: 1.15), fine: false, edges: zone),
            []
        )
        XCTAssertEqual(
            engine.process(frame: frame([(1, .began, 0.98, 0.98, 7.0, 7.5)], at: 1.35), fine: false, edges: zone),
            [.cornerDoubleTap(.topRight)]
        )
    }

    func testResetClearsPendingCornerTap() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(1, .began, 0.98, 0.98, 7.0, 7.5)], at: 1.0), fine: false, edges: zone)
        engine.reset()
        // The tap from before the reset must not pair with one after it.
        XCTAssertEqual(
            engine.process(frame: frame([(2, .began, 0.98, 0.98, 7.0, 7.5)], at: 1.2), fine: false, edges: zone),
            []
        )
    }

    func testResetClearsPendingBottomTap() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(1, .began, 0.5, 0.02, 7.0, 7.5)], at: 1.0), fine: false, edges: zone)
        _ = engine.process(frame: frame([(1, .ended, 0.5, 0.02, 7.0, 7.5)], at: 1.05), fine: false, edges: zone)
        engine.reset()
        _ = engine.process(frame: frame([(2, .began, 0.5, 0.02, 7.0, 7.5)], at: 1.2), fine: false, edges: zone)
        XCTAssertEqual(
            engine.process(frame: frame([(2, .ended, 0.5, 0.02, 7.0, 7.5)], at: 1.25), fine: false, edges: zone),
            []
        )
    }

    func testThirdCornerTapDoesNotFireAgain() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(1, .began, 0.98, 0.98, 7.0, 7.5)], at: 1.0), fine: false, edges: zone)
        XCTAssertEqual(
            engine.process(frame: frame([(2, .began, 0.98, 0.98, 7.0, 7.5)], at: 1.2), fine: false, edges: zone),
            [.cornerDoubleTap(.topRight)]
        )
        // The contact that fired is still down; it must not re-arm.
        XCTAssertEqual(
            engine.process(frame: frame([(2, .moved, 0.98, 0.98, 7.0, 7.5)], at: 1.24), fine: false, edges: zone),
            []
        )
        // An orphan third tap starts a new pair instead of firing.
        XCTAssertEqual(
            engine.process(frame: frame([(3, .began, 0.98, 0.98, 7.0, 7.5)], at: 1.4), fine: false, edges: zone),
            []
        )
        // The pair completes with a fourth tap, matching the bottom strip.
        XCTAssertEqual(
            engine.process(frame: frame([(4, .began, 0.98, 0.98, 7.0, 7.5)], at: 1.55), fine: false, edges: zone),
            [.cornerDoubleTap(.topRight)]
        )
    }

    func testBottomDoubleTap() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(1, .began, 0.5, 0.02, 7.0, 7.5)], at: 1.0), fine: false, edges: zone)
        _ = engine.process(frame: frame([(1, .ended, 0.5, 0.02, 7.0, 7.5)], at: 1.05), fine: false, edges: zone)
        _ = engine.process(frame: frame([(1, .began, 0.5, 0.02, 7.0, 7.5)], at: 1.2), fine: false, edges: zone)
        XCTAssertEqual(
            engine.process(frame: frame([(1, .ended, 0.5, 0.02, 7.0, 7.5)], at: 1.25), fine: false, edges: zone),
            [.mediaDoubleTap]
        )
    }

    func testBottomSwipeBetweenTapsDoesNotCountAsDoubleTap() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(1, .began, 0.5, 0.02, 7.0, 7.5)], at: 1.0), fine: false, edges: zone)
        _ = engine.process(frame: frame([(1, .ended, 0.5, 0.02, 7.0, 7.5)], at: 1.05), fine: false, edges: zone)

        _ = engine.process(frame: frame([(2, .began, 0.4, 0.02, 7.0, 7.5)], at: 1.1), fine: false, edges: zone)
        _ = engine.process(frame: frame([(2, .moved, 0.7, 0.02, 7.0, 7.5)], at: 1.15), fine: false, edges: zone)
        XCTAssertEqual(
            engine.process(frame: frame([(2, .ended, 0.7, 0.02, 7.0, 7.5)], at: 1.2), fine: false, edges: zone),
            [.mediaSwipe(.next)]
        )

        // A swipe ran between the two taps, so the second tap must not pair
        // with the first one.
        _ = engine.process(frame: frame([(3, .began, 0.5, 0.02, 7.0, 7.5)], at: 1.25), fine: false, edges: zone)
        XCTAssertEqual(
            engine.process(frame: frame([(3, .ended, 0.5, 0.02, 7.0, 7.5)], at: 1.3), fine: false, edges: zone),
            []
        )
    }

    func testBottomLongContactBetweenTapsDoesNotCountAsDoubleTap() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(1, .began, 0.5, 0.02, 7.0, 7.5)], at: 2.0), fine: false, edges: zone)
        _ = engine.process(frame: frame([(1, .ended, 0.5, 0.02, 7.0, 7.5)], at: 2.02), fine: false, edges: zone)

        // A held contact is not a tap. It must also end the pending tap.
        _ = engine.process(frame: frame([(2, .began, 0.5, 0.02, 7.0, 7.5)], at: 2.03), fine: false, edges: zone)
        XCTAssertEqual(
            engine.process(frame: frame([(2, .ended, 0.5, 0.02, 7.0, 7.5)], at: 2.34), fine: false, edges: zone),
            [.ended(.bottom)]
        )

        _ = engine.process(frame: frame([(3, .began, 0.5, 0.02, 7.0, 7.5)], at: 2.35), fine: false, edges: zone)
        XCTAssertEqual(
            engine.process(frame: frame([(3, .ended, 0.5, 0.02, 7.0, 7.5)], at: 2.39), fine: false, edges: zone),
            []
        )
    }

    func testBottomDuplicateContactIsNotADoubleTap() {
        let engine = GestureEngine()
        _ = engine.process(frame: frame([(1, .began, 0.5, 0.02, 7.0, 7.5)], at: 1.0), fine: false, edges: zone)
        _ = engine.process(frame: frame([(1, .ended, 0.5, 0.02, 7.0, 7.5)], at: 1.05), fine: false, edges: zone)
        _ = engine.process(frame: frame([(1, .began, 0.5, 0.02, 7.0, 7.5)], at: 1.08), fine: false, edges: zone)
        XCTAssertEqual(
            engine.process(frame: frame([(1, .ended, 0.5, 0.02, 7.0, 7.5)], at: 1.10), fine: false, edges: zone),
            []
        )
    }
}
