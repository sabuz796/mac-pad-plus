import XCTest
@testable import MacPadCore

final class ValueMapperTests: XCTestCase {
    func testNormalMapping() {
        let mapper = ValueMapper()
        XCTAssertEqual(mapper.value(start: 0.5, delta: 0.1, fine: false), 0.64, accuracy: 0.001)
    }

    func testFineMapping() {
        let mapper = ValueMapper()
        XCTAssertEqual(mapper.value(start: 0.5, delta: 0.1, fine: true), 0.549, accuracy: 0.001)
    }

    func testClamp() {
        let mapper = ValueMapper()
        XCTAssertEqual(mapper.value(start: 0.9, delta: 0.5, fine: false), 1)
        XCTAssertEqual(mapper.value(start: 0.1, delta: -0.5, fine: false), 0)
    }

    func testQuantize() {
        let mapper = ValueMapper()
        XCTAssertEqual(mapper.quantized(0.52, steps: 16), 0.5, accuracy: 0.001)
        XCTAssertEqual(mapper.quantized(0.55, steps: 16), 0.5625, accuracy: 0.001)
    }

    // The keyboard light moves from where it is: the first pull keeps 50%.
    func testKeyboardPullStartsFromTheCurrentLevel() {
        let mapper = ValueMapper()
        XCTAssertEqual(mapper.keyboardLevel(start: 0.5, rise: 0, room: 0.05), 0.5)
        XCTAssertEqual(mapper.keyboardLevel(start: 0.5, rise: -0.01, room: 0.05), 0.514, accuracy: 0.001)
    }

    // Down is brighter at the side edges' rate, so the same move does the same everywhere.
    func testKeyboardPullDownMatchesTheSideRate() {
        let mapper = ValueMapper()
        let side = mapper.value(start: 0.5, delta: 0.1, fine: false) - 0.5
        XCTAssertEqual(mapper.keyboardLevel(start: 0.5, rise: -0.1, room: 0.05) - 0.5, side, accuracy: 0.001)
        XCTAssertEqual(mapper.keyboardLevel(start: 0.9, rise: -0.5, room: 0.05), 1)
    }

    // Up is dimmer. The top edge leaves little room above the finger, so the
    // rim of the pad is always 0%.
    func testKeyboardPushUpReachesOffAtTheRim() {
        let mapper = ValueMapper()
        XCTAssertEqual(mapper.keyboardLevel(start: 0.5, rise: 0.05, room: 0.05), 0, accuracy: 0.001)
        XCTAssertEqual(mapper.keyboardLevel(start: 0.5, rise: 0.025, room: 0.05), 0.25, accuracy: 0.001)
        XCTAssertEqual(mapper.keyboardLevel(start: 0.5, rise: 0.2, room: 0.05), 0)
    }

    // Where the finger lands on a side edge no longer sets the level: a slide
    // low on the edge and one high on it both start at 50% and move alike.
    func testSideSlideMovesFromCurrentLevelWhereverItLands() {
        let mapper = ValueMapper()
        var results: [[Float]] = []
        for landing: Float in [0.25, 0.75] {
            let engine = GestureEngine()
            let zone = EdgeZone()
            var levels: [Float] = []
            func frame(_ phase: TouchSample.Phase, _ y: Float, _ t: Double) -> TouchFrame {
                TouchFrame(samples: [TouchSample(id: 1, phase: phase, x: 0.02, y: y, timestamp: t)], timestamp: t)
            }
            _ = engine.process(frame: frame(.began, landing, 0), fine: false, edges: zone)
            // Up at a steady pace, then back down to the landing spot. Steps
            // of 1/64 are exact, so both landings lock on the same frame.
            for step in 1...30 {
                let y = landing + Float(step <= 15 ? step : 30 - step) / 64
                for case let .moved(_, delta, _) in engine.process(frame: frame(.moved, y, Double(step) * 0.016), fine: false, edges: zone) {
                    levels.append(mapper.value(start: 0.5, delta: delta, fine: false))
                }
            }
            // No jump when the slide locks, and back at 50% where it began.
            XCTAssertEqual(levels.first ?? -1, 0.5, accuracy: 0.02)
            XCTAssertEqual(levels.last ?? -1, 0.5, accuracy: 0.001)
            results.append(levels)
        }
        XCTAssertEqual(results[0].count, results[1].count)
        for (low, high) in zip(results[0], results[1]) {
            XCTAssertEqual(low, high, accuracy: 0.001)
        }
    }

    func testSegment() {
        let mapper = ValueMapper()
        XCTAssertEqual(mapper.segment(0.52), 8)
        XCTAssertEqual(mapper.segment(-0.2), 0)
        XCTAssertEqual(mapper.segment(1.2), 16)
    }
}
