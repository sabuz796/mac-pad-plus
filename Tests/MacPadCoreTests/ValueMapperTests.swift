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

    func testSegment() {
        let mapper = ValueMapper()
        XCTAssertEqual(mapper.segment(0.52), 8)
        XCTAssertEqual(mapper.segment(-0.2), 0)
        XCTAssertEqual(mapper.segment(1.2), 16)
    }
}
