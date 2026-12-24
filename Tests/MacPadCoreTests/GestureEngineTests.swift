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

    // MARK: Slides from the ends of a side edge (owner, 2026-12-11: Full is the whole edge)

    private func run(_ engine: GestureEngine, _ steps: [(TouchSample.Phase, Float, Float, Double)], edges: EdgeZone? = nil) -> [[GestureEvent]] {
        steps.map { engine.process(frame: frame([(1, $0.0, $0.1, $0.2, 7.0, 7.5)], at: $0.3), fine: false, edges: edges ?? zone) }
    }

    func testBottomEndStartsASlideAfterAClearMove() {
        let out = run(GestureEngine(), [(.began, 0.02, 0.03, 1), (.moved, 0.02, 0.06, 1.05), (.moved, 0.02, 0.09, 1.10), (.moved, 0.02, 0.20, 1.20), (.ended, 0.02, 0.20, 1.30)])
        XCTAssertEqual(out[0], [])
        XCTAssertEqual(out[1], [], "under the start distance it is still a corner tap")
        XCTAssertEqual(out[2], [.began(.left)])
        assertMoved(out[3], edge: .left, delta: 0.12, fine: false)
        XCTAssertEqual(out[4], [.ended(.left)])
    }

    func testTopEndStartsASlideMovingDown() {
        let out = run(GestureEngine(), [(.began, 0.98, 0.97, 1), (.moved, 0.98, 0.90, 1.10), (.moved, 0.98, 0.80, 1.20)])
        XCTAssertEqual(out[0], [])
        XCTAssertEqual(out[1], [.began(.right)])
        assertMoved(out[2], edge: .right, delta: -0.12, fine: false)
    }

    func testCornerGapStartsASlideAfterAClearMove() {
        let out = run(GestureEngine(), [(.began, 0.02, 0.10, 1), (.moved, 0.02, 0.16, 1.10)])
        XCTAssertEqual(out[0], [])
        XCTAssertEqual(out[1], [.began(.left)])
    }

    func testCornerDoubleTapWithSmallDriftStillFires() {
        let out = run(GestureEngine(), [(.began, 0.02, 0.03, 1), (.moved, 0.02, 0.06, 1.05), (.began, 0.02, 0.03, 1.2)])
        XCTAssertEqual(out[1], [])
        XCTAssertEqual(out[2], [.cornerDoubleTap(.bottomLeft)])
    }

    func testSlideFromACornerIsNotTheFirstTapOfADoubleTap() {
        let out = run(GestureEngine(), [(.began, 0.02, 0.03, 1), (.moved, 0.02, 0.10, 1.05), (.ended, 0.02, 0.10, 1.10), (.began, 0.02, 0.03, 1.2)])
        XCTAssertEqual(out[1], [.began(.left)])
        XCTAssertEqual(out[2], [.ended(.left)])
        XCTAssertEqual(out[3], [])
    }

    func testInnerCornerSquareNeverStartsASlide() {
        // x 0.07 is in the corner square but outside the 5% side column.
        let out = run(GestureEngine(), [(.began, 0.07, 0.03, 1), (.moved, 0.07, 0.15, 1.10), (.moved, 0.07, 0.25, 1.20)])
        XCTAssertEqual(out.flatMap { $0 }, [])
    }

    func testSidewaysMoveFromACornerStartsNoSlide() {
        let out = run(GestureEngine(), [(.began, 0.02, 0.03, 1), (.moved, 0.10, 0.05, 1.10), (.moved, 0.20, 0.06, 1.20)])
        XCTAssertEqual(out.flatMap { $0 }, [])
        // Past the 0.05 move, but more sideways than up: still no slide.
        let diagonal = run(GestureEngine(), [(.began, 0.02, 0.03, 1), (.moved, 0.12, 0.09, 1.10), (.moved, 0.22, 0.15, 1.20)])
        XCTAssertEqual(diagonal.flatMap { $0 }, [])
    }

    func testEdgeEndTouchDuringTypingNeverBecomesASlide() {
        // The finger rests on the edge end, the user types, then the finger moves.
        let engine = GestureEngine()
        var out = run(engine, [(.began, 0.02, 0.03, 1)])
        engine.noteTyping(at: 1.1)
        out += run(engine, [(.moved, 0.02, 0.04, 1.5), (.moved, 0.02, 0.20, 2.0), (.moved, 0.02, 0.30, 2.1)])
        XCTAssertEqual(out.flatMap { $0 }, [])
    }

    func testTopEndIsOffBelowAFullActiveArea() {
        let half = EdgeZone(activeHeight: 0.5)
        let top = run(GestureEngine(), [(.began, 0.02, 0.97, 1), (.moved, 0.02, 0.85, 1.10)], edges: half)
        XCTAssertEqual(top.flatMap { $0 }, [])
        let bottom = run(GestureEngine(), [(.began, 0.02, 0.03, 1), (.moved, 0.02, 0.10, 1.10)], edges: half)
        XCTAssertEqual(bottom[1], [.began(.left)])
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

    // The pointer is released when a slide ends, so a slide the engine
    // starts must always end once every finger has lifted.
    func testEverySlideEndsAfterAllFingersLift() {
        var rng = SeededGenerator(seed: 42)
        var started = 0
        for run in 0..<2_000 {
            let engine = GestureEngine()
            var open = false
            var time = Double(run) * 10
            var fingers: [Int32: (x: Float, y: Float)] = [:]
            for _ in 0..<Int.random(in: 1...12, using: &rng) {
                time += Double.random(in: 0.005...0.2, using: &rng)
                var samples: [(Int32, TouchSample.Phase, Float, Float, Float, Float)] = []
                for (id, point) in fingers {
                    let lift = Int.random(in: 0..<6, using: &rng) == 0
                    let moved = (min(max(point.x + Float.random(in: -0.05...0.05, using: &rng), 0), 1),
                                 min(max(point.y + Float.random(in: -0.2...0.2, using: &rng), 0), 1))
                    samples.append((id, lift ? .ended : .moved, moved.0, moved.1, 7, 7.5))
                    fingers[id] = lift ? nil : moved
                }
                if fingers.count < 2, Bool.random(using: &rng) {
                    let id = Int32(fingers.count + 1 + Int(time))
                    let point = (x: Float.random(in: 0...1, using: &rng), y: Float.random(in: 0...1, using: &rng))
                    samples.append((id, .began, point.x, point.y, 7, 7.5))
                    fingers[id] = point
                }
                open = track(engine.process(frame: frame(samples, at: time), fine: false, edges: zone), open: open, started: &started)
            }
            time += 0.05
            let lifts = fingers.map { ($0.key, TouchSample.Phase.ended, $0.value.x, $0.value.y, Float(7), Float(7.5)) }
            open = track(engine.process(frame: frame(lifts, at: time), fine: false, edges: zone), open: open, started: &started)
            XCTAssertFalse(open, "run \(run): a slide stayed open after every finger lifted")
        }
        XCTAssertGreaterThan(started, 100, "the random frames must start real slides")
    }

    private func track(_ events: [GestureEvent], open: Bool, started: inout Int) -> Bool {
        var open = open
        for event in events {
            switch event {
            // Only level edges freeze the pointer. A bottom touch ends as a
            // swipe or a tap instead of an ended event.
            case .began(let edge) where edge != .bottom:
                open = true
                started += 1
            case .ended, .cancelled:
                open = false
            default:
                break
            }
        }
        return open
    }

    // MARK: Swap top and bottom (owner, 2026-12-12)

    private let swapped = EdgeZone(mediaEdge: .top)

    func testSwappedTopEdgeSwipesMedia() {
        let out = run(GestureEngine(), [(.began, 0.4, 0.97, 1), (.moved, 0.55, 0.97, 1.05), (.ended, 0.7, 0.97, 1.10)], edges: swapped)
        XCTAssertEqual(out[0], [.began(.top)])
        XCTAssertEqual(out[1], [], "a media swipe moves nothing while the finger is down")
        XCTAssertEqual(out[2], [.mediaSwipe(.next)])
    }

    func testSwappedTopEdgeDoubleTapPlaysOrPauses() {
        let out = run(GestureEngine(), [(.began, 0.5, 0.97, 1), (.ended, 0.5, 0.97, 1.05), (.began, 0.5, 0.97, 1.20), (.ended, 0.5, 0.97, 1.25)], edges: swapped)
        XCTAssertEqual(out.last, [.mediaDoubleTap])
    }

    // MARK: The keyboard light slides along its edge (owner, 2026-12-24)

    func testKeyboardEdgeSlidesRightToBrightenAndLeftToDim() {
        // From the middle of the edge, on the top and, swapped, on the bottom.
        for (edges, edge, y) in [(zone, Edge.top, Float(0.97)), (swapped, .bottom, 0.02)] {
            let right = run(GestureEngine(), [(.began, 0.5, y, 1), (.moved, 0.6, y, 1.10), (.moved, 0.7, y, 1.20)], edges: edges)
            XCTAssertEqual(right[0], [.began(edge)])
            assertMoved(right[2], edge: edge, delta: 0.15, fine: false)
            let left = run(GestureEngine(), [(.began, 0.5, y, 1), (.moved, 0.4, y, 1.10), (.moved, 0.3, y, 1.20)], edges: edges)
            assertMoved(left[2], edge: edge, delta: -0.15, fine: false)
        }
    }

    func testKeyboardSlideIgnoresUpAndDownDrift() {
        let out = run(GestureEngine(), [(.began, 0.5, 0.97, 1), (.moved, 0.6, 0.95, 1.10), (.moved, 0.7, 0.80, 1.20)])
        assertMoved(out[2], edge: .top, delta: 0.15, fine: false)
    }

    func testPullOnTheKeyboardEdgeChangesNothing() {
        for (edges, y, pulled) in [(zone, Float(0.97), Float(0.80)), (swapped, 0.02, 0.20)] {
            let out = run(GestureEngine(), [(.began, 0.5, y, 1), (.moved, 0.5, pulled, 1.10), (.moved, 0.7, pulled, 1.20)], edges: edges)
            XCTAssertEqual(out[1], [.cancelled])
            XCTAssertEqual(out[2], [])
        }
    }

    func testUnswappedBottomEdgeStillSwipesMedia() {
        let out = run(GestureEngine(), [(.began, 0.4, 0.02, 1), (.moved, 0.55, 0.02, 1.05), (.ended, 0.7, 0.02, 1.10)])
        XCTAssertEqual(out[2], [.mediaSwipe(.next)])
    }

    func testEngineSaysWhileItFollowsAMediaTouch() {
        // The app freezes the pointer for a media touch until this goes false:
        // a single tap ends with no event at all.
        let engine = GestureEngine()
        _ = run(engine, [(.began, 0.5, 0.02, 1)])
        XCTAssertTrue(engine.isTracking)
        let out = run(engine, [(.ended, 0.5, 0.02, 1.05)])
        XCTAssertEqual(out.flatMap { $0 }, [], "a first tap sends nothing")
        XCTAssertFalse(engine.isTracking)
    }

    func testTouchOutsideTheTopActiveAreaStartsNothing() {
        let narrow = EdgeZone(topActiveWidth: 0.5)
        let out = run(GestureEngine(), [(.began, 0.2, 0.97, 1), (.moved, 0.4, 0.97, 1.10), (.ended, 0.4, 0.97, 1.20)], edges: narrow)
        XCTAssertEqual(out.flatMap { $0 }, [])
    }
}

/// A small fixed-seed generator so the random test fails the same way every run.
private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
