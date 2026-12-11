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

    func testFullPullFromTopEdgeReachesFullBacklight() {
        let engine = GestureEngine()
        let zone = EdgeZone()
        let mapper = ValueMapper()
        // The slide starts at the inner border of the top edge, the shortest reachable pull.
        let began = TouchFrame(samples: [TouchSample(id: 1, phase: .began, x: 0.5, y: 1 - zone.width, timestamp: 1)], timestamp: 1)
        XCTAssertEqual(engine.process(frame: began, fine: false, edges: zone), [.began(.top)])
        let pulled = TouchFrame(samples: [TouchSample(id: 1, phase: .moved, x: 0.5, y: 0, timestamp: 1.2)], timestamp: 1.2)
        guard case let .moved(_, delta, _)? = engine.process(frame: pulled, fine: false, edges: zone).first else {
            return XCTFail("Expected a moved event")
        }

        let level = mapper.keyboardLevel(delta: delta, edgeWidth: zone.width, warmupDistance: engine.warmupDistance)
        XCTAssertEqual(level, 1, accuracy: 0.001)
        XCTAssertEqual(Int((mapper.quantized(level, steps: 16) * 16).rounded()), 16)
    }

    func testZeroPullIsZeroBacklight() {
        let mapper = ValueMapper()
        XCTAssertEqual(mapper.keyboardLevel(delta: 0, edgeWidth: 0.05, warmupDistance: 0.05), 0)
    }

    func testSegment() {
        let mapper = ValueMapper()
        XCTAssertEqual(mapper.segment(0.52), 8)
        XCTAssertEqual(mapper.segment(-0.2), 0)
        XCTAssertEqual(mapper.segment(1.2), 16)
    }
}

final class FingerPositionTests: XCTestCase {
    private let mapper = ValueMapper()

    func testFullEdgeBottomToTopIsZeroToFull() {
        XCTAssertEqual(mapper.position(y: ValueMapper.edgeMargin, activeHeight: 1), 0, accuracy: 0.001)
        XCTAssertEqual(mapper.position(y: 0.5, activeHeight: 1), 0.5, accuracy: 0.001)
        XCTAssertEqual(mapper.position(y: 1 - ValueMapper.edgeMargin, activeHeight: 1), 1, accuracy: 0.001)
    }

    func testSmallAreaIsTheWholeRange() {
        // Lower 1/2: the top of the area is full, past it stays full.
        XCTAssertEqual(mapper.position(y: 0.5 - ValueMapper.edgeMargin, activeHeight: 0.5), 1, accuracy: 0.001)
        XCTAssertEqual(mapper.position(y: 0.9, activeHeight: 0.5), 1)
        XCTAssertEqual(mapper.position(y: 0.0, activeHeight: 0.5), 0)
        XCTAssertEqual(mapper.position(y: 0.25, activeHeight: 0.5), 0.5, accuracy: 0.001)
    }

    func testSameSpotGivesSameLevelEveryTime() {
        XCTAssertEqual(mapper.position(y: 0.4, activeHeight: 0.75), mapper.position(y: 0.4, activeHeight: 0.75))
    }
}
